# ~/.config/pwsh/aliases.ps1  -- shortcuts + Linux muscle memory (zsh: aliases)
# pwsh aliases can't take arguments: anything with flags is a small function.

# ------------------------------------------------------------------ listing / navigation
if (Get-Command eza -ErrorAction Ignore) {
    function l  { eza -1 --sort=modified --reverse --group-directories-first --color=auto @args }   # zsh: ls -1t
    function ll { eza -la --group-directories-first @args }
}
function ..   { Set-Location .. }
function ...  { Set-Location ../.. }
function mkcd { param([Parameter(Mandatory)][string]$Path) New-Item -ItemType Directory -Path $Path -Force | Out-Null; Set-Location $Path }
function touch { param([Parameter(Mandatory)][string]$Path) if (Test-Path $Path) { (Get-Item $Path).LastWriteTime = Get-Date } else { New-Item -ItemType File -Path $Path | Out-Null } }
function which { param([Parameter(Mandatory)][string]$Name) (Get-Command $Name -All).Source }

# ------------------------------------------------------------------ profile / dotfiles
# No 'reload' function: dot-sourcing inside a function loads into the FUNCTION's scope,
# so new/changed functions vanish when it returns. Open a new tab, or type at the prompt:
#     . $PROFILE.CurrentUserAllHosts

# Pull pwsh/ from the WSL repo into local staging, deploy. -Packages also runs install-packages.ps1.
# Copy (not run from \\wsl.localhost): UNC scripts are blocked by RemoteSigned.
function Update-Dotfiles {
    [CmdletBinding(SupportsShouldProcess)]
    param([switch]$Packages)
    $src = (wsl.exe -e sh -c 'wslpath -w "$HOME/.dotfiles/pwsh"' | Out-String).Trim()
    if (-not $src -or -not (Test-Path $src)) { throw "WSL repo not found ($src)" }
    $pwshStage = Join-Path $HOME '.dotfiles' 'pwsh'
    if ($PSCmdlet.ShouldProcess($pwshStage, "Copy $src")) {
        New-Item -ItemType Directory -Path $pwshStage -Force | Out-Null
        Copy-Item -Path (Join-Path $src '*') -Destination $pwshStage -Recurse -Force   # contents, avoids pwsh\pwsh nesting
    }
    if ($Packages) { & (Join-Path $pwshStage 'install-packages.ps1') -WhatIf:$WhatIfPreference }
    & (Join-Path $pwshStage 'install.ps1') -WhatIf:$WhatIfPreference
}
Set-Alias dots Update-Dotfiles
