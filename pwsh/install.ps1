#Requires -Version 7.4
<#
.SYNOPSIS
    Deploy pwsh dotfiles: copy *.ps1 parts to ~/.config/pwsh and point $PROFILE at them.

.DESCRIPTION
    Also copies ../helix/*.toml to %APPDATA%\helix and merges wt.json into
    Windows Terminal settings.json (backups first).
    Run from the local staging copy (not \\wsl$), after install-packages.ps1:
        ./install.ps1 -WhatIf
        ./install.ps1
    $PROFILE.CurrentUserAllHosts gets a one-line stub. An existing profile that is not
    the stub is backed up first (profile.ps1.bak-<timestamp>).
#>
[CmdletBinding(SupportsShouldProcess)]
param()

$ErrorActionPreference = 'Stop'

$dest   = Join-Path $HOME '.config' 'pwsh'
$marker = '# managed by dotfiles/pwsh/install.ps1'
$stub   = @(
    $marker
    ". (Join-Path `$HOME '.config' 'pwsh' 'profile.ps1')"
) -join [Environment]::NewLine

# ------------------------------------------------------------------ copy parts
# Installers and package lists stay in staging; only profile parts are deployed.
$parts = Get-ChildItem $PSScriptRoot -File -Filter '*.ps1' |
         Where-Object Name -notlike 'install*'

if (-not (Test-Path $dest) -and $PSCmdlet.ShouldProcess($dest, 'Create directory')) {
    New-Item -ItemType Directory -Path $dest -Force | Out-Null
}
foreach ($f in $parts) {
    $target = Join-Path $dest $f.Name
    if ($PSCmdlet.ShouldProcess($target, "Copy $($f.Name)")) {
        Copy-Item -LiteralPath $f.FullName -Destination $target -Force
    }
}

# ------------------------------------------------------------------ $PROFILE stub
$profilePath = $PROFILE.CurrentUserAllHosts
$current = if (Test-Path $profilePath) { Get-Content -LiteralPath $profilePath -Raw } else { $null }

if ($current -and $current.Trim() -eq $stub.Trim()) {
    Write-Output "Profile stub: already in place ($profilePath)"
} else {
    if ($current) {
        $backup = "$profilePath.bak-$(Get-Date -Format 'yyyyMMdd-HHmmss')"
        if ($PSCmdlet.ShouldProcess($backup, 'Back up existing profile')) {
            Copy-Item -LiteralPath $profilePath -Destination $backup
            Write-Output "Profile backup: $backup"
        }
    }
    if ($PSCmdlet.ShouldProcess($profilePath, 'Write profile stub')) {
        New-Item -ItemType Directory -Path (Split-Path $profilePath) -Force | Out-Null
        Set-Content -LiteralPath $profilePath -Value $stub -Encoding utf8NoBOM
        Write-Output "Profile stub: written ($profilePath)"
    }
}

# ------------------------------------------------------------------ helix (sibling helix/ folder in staging)
# Linux: ~/.config/helix   Windows: %APPDATA%\helix. Runtime (grammars, themes) ships with the winget zip.
$hxSrc  = Join-Path (Split-Path $PSScriptRoot) 'helix'
$hxDest = Join-Path $env:APPDATA 'helix'
if ($env:APPDATA -and (Test-Path $hxSrc)) {
    foreach ($f in Get-ChildItem $hxSrc -File -Filter '*.toml') {
        $target = Join-Path $hxDest $f.Name
        $same = (Test-Path $target) -and
                ((Get-FileHash $target).Hash -eq (Get-FileHash $f.FullName).Hash)
        if ($same) { continue }
        if ($PSCmdlet.ShouldProcess($target, "Copy helix/$($f.Name)")) {
            New-Item -ItemType Directory -Path $hxDest -Force | Out-Null
            if (Test-Path $target) { Copy-Item -LiteralPath $target -Destination "$target.bak-$(Get-Date -Format 'yyyyMMdd-HHmmss')" }
            Copy-Item -LiteralPath $f.FullName -Destination $target -Force
            Write-Output "helix: $($f.Name) -> $hxDest"
        }
    }
}

# ------------------------------------------------------------------ Windows Terminal (partial merge)
# wt.json holds only my keys; WT's generated profile list stays untouched and out of the repo.
# defaultProfileSource is resolved to the GUID of the matching generated profile.
$wtSettings = Join-Path $env:LOCALAPPDATA 'Packages' 'Microsoft.WindowsTerminal_8wekyb3d8bbwe' 'LocalState' 'settings.json'
$wtMine     = Join-Path $PSScriptRoot 'wt.json'

if ((Test-Path $wtSettings) -and (Test-Path $wtMine)) {
    $raw  = Get-Content -LiteralPath $wtSettings -Raw
    $cfg  = $raw | ConvertFrom-Json -AsHashtable          # ordered; JSONC comments are accepted
    $mine = Get-Content -LiteralPath $wtMine -Raw | ConvertFrom-Json -AsHashtable

    if ($mine.Contains('defaultProfileSource')) {
        $src = $mine.defaultProfileSource
        $p = $cfg.profiles.list | Where-Object { $_.source -eq $src -and -not $_.hidden } | Select-Object -First 1
        if ($p) { $cfg.defaultProfile = $p.guid } else { Write-Warning "WT: no visible profile with source $src" }
        $mine.Remove('defaultProfileSource')
    }
    if ($mine.profiles -and $mine.profiles.defaults) {
        if (-not $cfg.profiles.defaults) { $cfg.profiles.defaults = [ordered]@{} }
        foreach ($k in $mine.profiles.defaults.Keys) { $cfg.profiles.defaults[$k] = $mine.profiles.defaults[$k] }
    }
    if ($mine.schemes) {
        $names = $mine.schemes | ForEach-Object { $_.name }
        $cfg.schemes = @(@($cfg.schemes) | Where-Object { $_ -and $_.name -notin $names }) + @($mine.schemes)
    }
    if ($mine.keybindings) {
        # replace by keys, keep every other binding (WT writes its own ctrl+c / ctrl+v entries)
        $keys = $mine.keybindings | ForEach-Object { $_.keys }
        $cfg.keybindings = @(@($cfg.keybindings) | Where-Object { $_ -and $_.keys -notin $keys }) + @($mine.keybindings)
    }
    foreach ($k in @($mine.Keys | Where-Object { $_ -notin 'profiles', 'schemes', 'keybindings' })) { $cfg[$k] = $mine[$k] }

    $before = $raw | ConvertFrom-Json -AsHashtable | ConvertTo-Json -Depth 32
    $after  = $cfg | ConvertTo-Json -Depth 32
    if ($before -eq $after) {
        Write-Output 'WT settings: already up to date'
    } else {
        $backup = "$wtSettings.bak-$(Get-Date -Format 'yyyyMMdd-HHmmss')"
        if ($PSCmdlet.ShouldProcess($wtSettings, 'Merge wt.json (backup first)')) {
            Copy-Item -LiteralPath $wtSettings -Destination $backup
            Set-Content -LiteralPath $wtSettings -Value $after -Encoding utf8NoBOM
            Write-Output "WT settings: merged (backup $backup)"
        }
    }
} elseif (Test-Path $wtMine) {
    Write-Warning "WT settings not found ($wtSettings): Windows Terminal not installed from Store?"
}

$verb = if ($WhatIfPreference) { 'Would deploy' } else { 'Deployed' }
Write-Output "$verb $(@($parts).Count) part(s) to $dest. Open a new tab to load."
