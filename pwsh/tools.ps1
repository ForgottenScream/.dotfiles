# ~/.config/pwsh/tools.ps1  -- external tools (zsh: zoxide init, fzf key-bindings)

# ------------------------------------------------------------------ zoxide as n / ni (zsh: --cmd n)
# Hooks directory changes via LocationChangedAction, does not touch prompt().
if (Get-Command zoxide -ErrorAction Ignore) {
    Invoke-Expression (& { (zoxide init powershell --cmd n | Out-String) })
}

# ------------------------------------------------------------------ fzf key bindings (PSFzf)
# Ctrl+T = insert file path, Alt+C = cd into dir. No Ctrl+R: history is off.
if ((Get-Command fzf -ErrorAction Ignore) -and (Get-Module -ListAvailable PSFzf)) {
    Import-Module PSFzf
    Set-PsFzfOption -PSReadlineChordProvider 'Ctrl+t' -PSReadlineChordSetLocation 'Alt+c'
}
