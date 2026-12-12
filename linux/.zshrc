# Managed by dotfiles; local overrides: ~/.config/dotfiles/local.zsh
export PATH="$HOME/.local/bin:$PATH"
HISTFILE="$HOME/.zsh_history"
HISTSIZE=10000
SAVEHIST=10000
setopt HIST_IGNORE_DUPS SHARE_HISTORY AUTO_CD
bindkey -e
autoload -Uz compinit
compinit
zstyle ':completion:*' menu select
bindkey '^[[Z' reverse-menu-complete
export FZF_DEFAULT_COMMAND='fd --type f --hidden --exclude .git'
export FZF_CTRL_T_COMMAND="$FZF_DEFAULT_COMMAND"
export FZF_DEFAULT_OPTS='--height=60% --layout=reverse --border=rounded --info=inline --pointer=❯ --marker=✓ --color=fg:#c0caf5,bg:#1a1b26 --color=hl:#7aa2f7,fg+:#c0caf5,bg+:#283457 --color=hl+:#7dcfff,info:#565f89,marker:#9ece6a --color=prompt:#7aa2f7,spinner:#bb9af7,pointer:#7dcfff --color=header:#565f89,border:#414868'
if (( $+commands[fzf] )); then
    if fzf --zsh >/dev/null 2>&1; then
        source <(fzf --zsh)
    else
        for f in /usr/share/doc/fzf/examples/{key-bindings,completion}.zsh; do
            [[ -r "$f" ]] && source "$f"
        done
    fi
fi
if (( $+commands[eza] )); then
    alias ls='eza --icons=auto'
    alias ll='eza -la --icons=auto --group-directories-first'
else
    alias ll='ls -al --color=auto'
fi
alias ..='cd ..'
alias ...='cd ../..'
if (( $+commands[zoxide] )); then eval "$(zoxide init zsh)"; fi
function y() {
    local tmp cwd rc
    tmp=$(mktemp) || return
    command yazi "$@" --cwd-file="$tmp"
    rc=$?
    if [[ -s "$tmp" ]]; then
        cwd=$(cat -- "$tmp")
        [[ -d "$cwd" && "$cwd" != "$PWD" ]] && builtin cd -- "$cwd"
    fi
    rm -f -- "$tmp"
    return $rc
}
function hl() { python3 "$HOME/.config/dotfiles/highlight.py"; }
function hlm() { python3 "$HOME/.config/dotfiles/highlight.py" --multiline; }
function ol() {
    if (( $+commands[ollama] )); then command ollama list
    elif (( $+commands[ollama.exe] )); then command ollama.exe list
    else print -u2 'Ollama is not available'; return 127
    fi | python3 "$HOME/.config/dotfiles/highlight.py" --ollama
}
export NVM_DIR="$HOME/.nvm"
[[ -s "$NVM_DIR/nvm.sh" ]] && source "$NVM_DIR/nvm.sh"
[[ -r /usr/share/zsh-autosuggestions/zsh-autosuggestions.zsh ]] && source /usr/share/zsh-autosuggestions/zsh-autosuggestions.zsh
ZSH_AUTOSUGGEST_HIGHLIGHT_STYLE='fg=#414868'
if (( $+commands[oh-my-posh] )); then
    eval "$(oh-my-posh init zsh --config "$HOME/devprompt.omp.json")"
fi
[[ -r "$HOME/.config/dotfiles/local.zsh" ]] && source "$HOME/.config/dotfiles/local.zsh"
# Syntax highlighting must load after other interactive plugins.
if [[ -r /usr/share/zsh-syntax-highlighting/zsh-syntax-highlighting.zsh ]]; then
    source /usr/share/zsh-syntax-highlighting/zsh-syntax-highlighting.zsh
    ZSH_HIGHLIGHT_STYLES[command]='fg=#7dcfff'
    ZSH_HIGHLIGHT_STYLES[builtin]='fg=#7dcfff'
    ZSH_HIGHLIGHT_STYLES[single-quoted-argument]='fg=#9ece6a'
    ZSH_HIGHLIGHT_STYLES[double-quoted-argument]='fg=#9ece6a'
    ZSH_HIGHLIGHT_STYLES[unknown-token]='fg=#f7768e'
    ZSH_HIGHLIGHT_STYLES[comment]='fg=#565f89'
fi
