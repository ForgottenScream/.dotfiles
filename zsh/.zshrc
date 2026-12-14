#!/usr/bin/env zsh
# ~/.config/zsh/.zshrc

# --- Shell Options ---
setopt AUTO_PARAM_SLASH
unsetopt CASE_GLOB
unset HISTFILE
HISTSIZE=0
SAVEHIST=0
setopt NO_HIST_BEEP
setopt NO_HIST_VERIFY

# --- Vi mode ---
bindkey -v
export KEYTIMEOUT=1

autoload edit-command-line
zle -N edit-command-line
bindkey -M vicmd v edit-command-line

# Block cursor in normal mode, beam cursor in insert mode
function zle-keymap-select {
    if [[ ${KEYMAP} == vicmd ]]; then
        echo -ne '\e[2 q'
    else
        echo -ne '\e[6 q'
    fi
}
zle -N zle-keymap-select

function zle-line-init() {
    zle -K viins
    echo -ne '\e[6 q'
}
zle -N zle-line-init

function vi-yank-clipboard {
    zle vi-yank
    echo "$CUTBUFFER" | xsel -ib
}
zle -N vi-yank-clipboard
bindkey -M vicmd 'y' vi-yank-clipboard

autoload -Uz compinit; compinit

#Autocomplete hidden files
_comp_options+=(globdots)
source "$ZDOTDIR/external/completion.zsh"

fpath=("$ZDOTDIR/external" $fpath)
autoload -Uz prompt_purification_setup && prompt_purification_setup

# --- Aliases ---
source "$ZDOTDIR/aliases"

# --- Fzf ---
# fzf >= 0.48 ships its own key bindings and completion
if command -v fzf &>/dev/null; then
    source <(fzf --zsh)
fi

# --- X Resources ---
[[ -n $DISPLAY ]] && xrdb -merge "$DOTFILES/X11/.Xresources" &>/dev/null

# --- Auto-start i3 (on tty1) ---
if [ "$(tty)" = "/dev/tty1" ]; then
    pgrep -x i3 >/dev/null || exec startx "$XDG_CONFIG_HOME/X11/.xinitrc" &>/dev/null
fi

# --- Auto-start tmux ---
if command -v tmux &>/dev/null && [[ -z "$TMUX" ]] && [[ "$TERM" != "linux" ]]; then
    tmux attach-session -t default 2>/dev/null || tmux new-session -s default
fi

# Generated for envman. Do not edit.
[ -s "$HOME/.config/envman/load.sh" ] && source "$HOME/.config/envman/load.sh"

eval "$(zoxide init zsh --cmd n)"

# --- Plugins (must be last) ---
for f in /usr/share/{zsh/plugins/,}zsh-syntax-highlighting/zsh-syntax-highlighting.zsh; do
    [[ -r $f ]] && { source "$f"; break; }
done
unset f
