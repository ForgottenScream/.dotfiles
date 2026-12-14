# ~/.config/pwsh/env.ps1  -- environment (zsh: .zshenv)

# ------------------------------------------------------------------ editors
# nvim default; helix while migrating. Switch per session: $env:EDITOR = 'hx'
$env:EDITOR = 'nvim'
$env:VISUAL = $env:EDITOR          # PSReadLine ViEditVisually (v) reads VISUAL, then EDITOR

# ------------------------------------------------------------------ fzf
$env:FZF_DEFAULT_COMMAND = "rg --files --hidden --glob '!.git'"
$env:FZF_CTRL_T_COMMAND  = $env:FZF_DEFAULT_COMMAND

# ------------------------------------------------------------------ pwsh itself
$env:POWERSHELL_UPDATECHECK = 'Off'   # updates come via Microsoft Update (MSI USE_MU=1), no startup nag
