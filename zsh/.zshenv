#!/usr/bin/env zsh
# ~/.zshenv
# Sourced by every zsh, including scripts: environment only, nothing interactive.

# XDG Base Directories
export XDG_CONFIG_HOME="$HOME/.config"
export XDG_DATA_HOME="$HOME/.local/share"
export XDG_CACHE_HOME="$HOME/.cache"
export ZDOTDIR="$XDG_CONFIG_HOME/zsh"
export DOTFILES="$HOME/.dotfiles"

# Editors
export EDITOR="nvim"
export VISUAL="$EDITOR"

# Paths (typeset -U drops duplicates, so nested shells do not grow PATH)
typeset -U path PATH
path=(
    "$HOME/.local/bin"
    "$HOME/.cargo/bin"
    "${GOPATH:-$HOME/go}/bin"
    $path
)
export PATH

# Fzf
export FZF_DEFAULT_COMMAND="rg --files --hidden --glob '!.git'"
export FZF_CTRL_T_COMMAND="$FZF_DEFAULT_COMMAND"
