#Requires -Version 7.4
<#
.SYNOPSIS
    Deploy pwsh dotfiles: copy *.ps1 parts to ~/.config/pwsh and point $PROFILE at them.

.DESCRIPTION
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

Write-Output "Deployed $(@($parts).Count) part(s) to $dest. Open a new tab to load."
