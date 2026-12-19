#Requires -Version 7.4
<#
.SYNOPSIS
    Install missing / upgrade outdated tools from packages.psd1 (+ packages.local.psd1 overlay).

.DESCRIPTION
    WinGet  : Microsoft.WinGet.Client cmdlets (objects, no text parsing).
              Scope User  -> silent, no admin.
              Scope Machine -> winget default mode, installer raises UAC (admin credentials).
    Modules : PSResourceGet, CurrentUser scope, highest version inside the Version range.
    GitHub  : release asset zip, latest tag, extracted to Dest, optional Authenticode check.
    Overlay : $env:PWSH_LOCAL > $env:OneDriveCommercial\Projects\pwsh-local > ~/.config/pwsh

    Run as daily user from the copied folder (local path, not \\wsl$):
        ./install-packages.ps1 -WhatIf
        ./install-packages.ps1
        ./install-packages.ps1 -Prune      # also remove older module versions
#>
[CmdletBinding(SupportsShouldProcess)]
param(
    [string]$LocalPath,
    [switch]$SkipWinGet,
    [switch]$SkipModules,
    [switch]$SkipGitHub,
    [switch]$Prune          # remove CurrentUser module versions older than the target
)

$ErrorActionPreference = 'Stop'

# ------------------------------------------------------------------ overlay folder
function Resolve-LocalOverlay {
    param([string]$Override)
    $candidates = @(
        $Override
        $env:PWSH_LOCAL
        if ($env:OneDriveCommercial) { Join-Path $env:OneDriveCommercial 'Projects/pwsh-local' }
        Join-Path $HOME '.config/pwsh'
    ) | Where-Object { $_ }
    $candidates | Where-Object { Test-Path (Join-Path $_ 'packages.local.psd1') } | Select-Object -First 1
}

# ------------------------------------------------------------------ load + merge lists
$base = Import-PowerShellDataFile (Join-Path $PSScriptRoot 'packages.psd1')
$winget = @($base.WinGet)
$modules = @($base.PSResource)
$ignoreDup = @($base.IgnoreDuplicates)
$github = @($base.GitHubRelease)

$overlay = Resolve-LocalOverlay -Override $LocalPath
if ($overlay) {
    $extra = Import-PowerShellDataFile (Join-Path $overlay 'packages.local.psd1')
    $winget += @($extra.WinGet)
    $modules += @($extra.PSResource)
    $ignoreDup += @($extra.IgnoreDuplicates)
    $github += @($extra.GitHubRelease)
    Write-Verbose "Overlay: $overlay"
} else {
    Write-Verbose 'Overlay: none found'
}

$winget = $winget | Where-Object { $_ } | ForEach-Object { [pscustomobject]$_ }
$modules = $modules | Where-Object { $_ } | ForEach-Object { [pscustomobject]$_ }
$github = $github | Where-Object { $_ } | ForEach-Object { [pscustomobject]$_ }
$ignoreKeys = $ignoreDup | Where-Object { $_ } | ForEach-Object { "$($_.Name)|$($_.Version)" }

$report = [System.Collections.Generic.List[object]]::new()
function Add-Row ($Kind, $Name, $Have, $Want, $Action, $Result) {
    $Result = "$Result" -replace '\s+', ' '   # one line per row, even for multi-line error text
    $report.Add([pscustomobject]@{
        Kind = $Kind; Name = $Name; Installed = $Have; Target = $Want; Action = $Action; Result = $Result
    })
}

# ------------------------------------------------------------------ bootstrap WinGet module
if (-not $SkipWinGet -and -not (Get-Module -ListAvailable Microsoft.WinGet.Client)) {
    if ($PSCmdlet.ShouldProcess('Microsoft.WinGet.Client', 'Install-PSResource (bootstrap)')) {
        Install-PSResource -Name Microsoft.WinGet.Client -Scope CurrentUser -TrustRepository -Quiet -Verbose:$false
    }
}

# ------------------------------------------------------------------ winget packages
if (-not $SkipWinGet -and (Get-Module -ListAvailable Microsoft.WinGet.Client)) {
    Import-Module Microsoft.WinGet.Client

    foreach ($p in $winget) {
        $scope = if ($p.Scope -eq 'Machine') { 'System' } else { 'User' }
        $mode = if ($scope -eq 'System') { 'Default' } else { 'Silent' }   # Default keeps UAC prompt possible
        $pkg = Get-WinGetPackage -Id $p.Id -MatchOption Equals -ErrorAction SilentlyContinue | Select-Object -First 1

        $action = if (-not $pkg) { 'install' } elseif ($pkg.IsUpdateAvailable) { 'upgrade' } else { 'none' }
        $have = if ($pkg) { $pkg.InstalledVersion } else { '-' }
        $want = if ($pkg -and $pkg.AvailableVersions) { $pkg.AvailableVersions[0] } else { 'latest' }

        if ($action -eq 'none') { Add-Row winget $p.Id $have $have 'none' 'ok'; continue }
        if (-not $PSCmdlet.ShouldProcess("$($p.Id) ($scope)", "winget $action")) {
            Add-Row winget $p.Id $have $want $action 'whatif'; continue
        }

        try {
            $common = @{ Id = $p.Id; MatchOption = 'Equals'; Mode = $mode }
            $r = if ($action -eq 'install') { Install-WinGetPackage @common -Scope $scope }
                 else                       { Update-WinGetPackage  @common }
            Add-Row winget $p.Id $have $want $action "$($r.Status)$(if ($r.RebootRequired) { ' (reboot)' })"
        } catch {
            Add-Row winget $p.Id $have $want $action "FAIL: $($_.Exception.Message)"
        }
    }
}

# ------------------------------------------------------------------ PSGallery modules
if (-not $SkipModules) {
    foreach ($m in $modules) {
        $findArgs = @{ Name = $m.Name; Repository = 'PSGallery' }
        if ($m.Version) { $findArgs.Version = $m.Version }

        try {
            $target = Find-PSResource @findArgs -Verbose:$false | Sort-Object Version -Descending | Select-Object -First 1
        } catch {
            Add-Row module $m.Name '-' $m.Version 'find' "FAIL: $($_.Exception.Message)"; continue
        }
        $have = Get-InstalledPSResource -Name $m.Name -Scope CurrentUser -ErrorAction SilentlyContinue -Verbose:$false |
                Sort-Object Version -Descending | Select-Object -First 1

        $action = if (-not $have) { 'install' } elseif ($have.Version -lt $target.Version) { 'upgrade' } else { 'none' }
        $haveV = if ($have) { $have.Version } else { '-' }

        if ($action -eq 'none') { Add-Row module $m.Name $haveV $target.Version 'none' 'ok'; continue }
        if (-not $PSCmdlet.ShouldProcess("$($m.Name) $($target.Version)", "module $action")) {
            Add-Row module $m.Name $haveV $target.Version $action 'whatif'; continue
        }

        try {
            Install-PSResource -Name $m.Name -Version $target.Version.ToString() -Scope CurrentUser -TrustRepository -Quiet -Verbose:$false
            Add-Row module $m.Name $haveV $target.Version $action 'ok'
        } catch {
            Add-Row module $m.Name $haveV $target.Version $action "FAIL: $($_.Exception.Message)"
        }
    }
}

# ------------------------------------------------------------------ prune old module versions
# Install-PSResource adds versions side by side; old ones pile up (Graph ~40 MB each) and can
# shadow or conflict (the Graph.Authentication 2.41.1 issue). Only CurrentUser, only listed modules,
# only versions below the target. A version loaded in this session is locked: reported, not fatal.
if ($Prune -and -not $SkipModules) {
    foreach ($m in $modules) {
        $findArgs = @{ Name = $m.Name; Repository = 'PSGallery' }
        if ($m.Version) { $findArgs.Version = $m.Version }
        $target = try { Find-PSResource @findArgs -Verbose:$false | Sort-Object Version -Descending | Select-Object -First 1 } catch { $null }
        if (-not $target) { continue }

        $old = Get-InstalledPSResource -Name $m.Name -Scope CurrentUser -ErrorAction SilentlyContinue -Verbose:$false |
               Where-Object { $_.Version -lt $target.Version }
        foreach ($o in $old) {
            if (-not $PSCmdlet.ShouldProcess("$($m.Name) $($o.Version)", 'Uninstall old version')) {
                Add-Row prune $m.Name $o.Version $target.Version 'remove' 'whatif'; continue
            }
            try {
                Uninstall-PSResource -Name $m.Name -Version $o.Version.ToString() -Scope CurrentUser -Verbose:$false
                Add-Row prune $m.Name $o.Version $target.Version 'remove' 'ok'
            } catch {
                Add-Row prune $m.Name $o.Version $target.Version 'remove' "FAIL: $($_.Exception.Message)"
            }
        }
    }
}

# ------------------------------------------------------------------ GitHub release assets
if (-not $SkipGitHub) {
    foreach ($g in $github) {
        $dest   = $g.Dest -replace '^~', $HOME
        $marker = Join-Path $dest '.release'
        $have   = if (Test-Path $marker) { (Get-Content -LiteralPath $marker -Raw).Trim() } else { '-' }

        try {
            $rel = Invoke-RestMethod -Uri "https://api.github.com/repos/$($g.Repo)/releases/latest" -Verbose:$false
        } catch {
            Add-Row github $g.Repo $have '?' 'find' "FAIL: $($_.Exception.Message)"; continue
        }
        $want  = $rel.tag_name
        $asset = $rel.assets | Where-Object name -eq $g.Asset | Select-Object -First 1
        if (-not $asset) { Add-Row github $g.Repo $have $want 'find' "FAIL: asset $($g.Asset) not in $want"; continue }

        $action = if ($have -eq '-') { 'install' } elseif ($have -ne $want) { 'upgrade' } else { 'none' }
        if ($action -eq 'none') { Add-Row github $g.Repo $have $want 'none' 'ok'; continue }
        if (-not $PSCmdlet.ShouldProcess("$($g.Repo) $want -> $dest", "github $action")) {
            Add-Row github $g.Repo $have $want $action 'whatif'; continue
        }

        $zip = Join-Path ([IO.Path]::GetTempPath()) "$([guid]::NewGuid()).zip"
        $tmp = "$dest.new"
        try {
            Invoke-WebRequest -Uri $asset.browser_download_url -OutFile $zip -Verbose:$false
            if (Test-Path $tmp) { Remove-Item $tmp -Recurse -Force }
            Expand-Archive -LiteralPath $zip -DestinationPath $tmp -Force

            if ($g.Verify -and $IsWindows) {
                $sig = Get-AuthenticodeSignature (Join-Path $tmp $g.Verify)
                if ($sig.Status -ne 'Valid' -or $sig.SignerCertificate.Subject -notmatch 'O=Microsoft Corporation') {
                    throw "signature check failed on $($g.Verify): $($sig.Status)"
                }
            }
            # swap: old folder out, new folder in (fails if the LSP is running and holds files)
            if (Test-Path $dest) { Remove-Item $dest -Recurse -Force }
            New-Item -ItemType Directory -Path (Split-Path $dest) -Force | Out-Null
            Move-Item -LiteralPath $tmp -Destination $dest
            Set-Content -LiteralPath $marker -Value $want -Encoding utf8NoBOM
            Add-Row github $g.Repo $have $want $action 'ok'
        } catch {
            Add-Row github $g.Repo $have $want $action "FAIL: $($_.Exception.Message)"
        } finally {
            Remove-Item $zip, $tmp -Recurse -Force -ErrorAction Ignore
        }
    }
}

# ------------------------------------------------------------------ duplicates outside CurrentUser
# pwsh loads modules from every $env:PSModulePath entry, but PSResourceGet only manages its own scopes.
# A copy elsewhere (e.g. Windows PowerShell 5.1 AllUsers) can shadow or conflict after upgrades.
if (-not $SkipModules) {
    $userModules = Join-Path ([Environment]::GetFolderPath('MyDocuments')) 'PowerShell' 'Modules'   # native separators, -like is literal
    foreach ($m in $modules) {
        Get-Module -ListAvailable -Name $m.Name -Verbose:$false |
            Where-Object { $_.ModuleBase -notlike "$userModules*" -and "$($_.Name)|$($_.Version)" -notin $ignoreKeys } |
            ForEach-Object { Write-Warning "Duplicate: $($_.Name) $($_.Version) also in $($_.ModuleBase)" }
    }
}

# ------------------------------------------------------------------ report
$report | Format-Table -AutoSize
if ($report.Result -match '^FAIL') { exit 1 }
