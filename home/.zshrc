# =============================================================================
# Zsh Configuration — Minimal, Cross-Platform (macOS & Linux), Vi-Mode
# Managed by mise dotfiles
# =============================================================================

# -----------------------------------------------------------------------------
# 1. OS & Package Manager Paths
# -----------------------------------------------------------------------------
typeset -U path PATH

if [[ "$OSTYPE" == darwin* ]]; then
    if [[ -d /opt/homebrew ]]; then
        export HOMEBREW_PREFIX="/opt/homebrew"
        export HOMEBREW_CELLAR="/opt/homebrew/Cellar"
        export HOMEBREW_REPOSITORY="/opt/homebrew"
        path=("/opt/homebrew/bin" "/opt/homebrew/sbin" $path)
        fpath=("/opt/homebrew/share/zsh/site-functions" $fpath)
    elif [[ -x /usr/local/bin/brew ]]; then
        eval "$(/usr/local/bin/brew shellenv)"
    fi
elif [[ -d /home/linuxbrew/.linuxbrew ]]; then
    eval "$(/home/linuxbrew/.linuxbrew/bin/brew shellenv)"
fi

export GOPATH="${GOPATH:-$HOME/go}"
export GOBIN="$GOPATH/bin"
export GOTESTS_TEMPLATE="testify"

path=(
    "$HOME/.local/bin"
    "$HOME/bin"
    "$GOBIN"
    "$HOME/.atuin/bin"
    $path
)
export PATH

# -----------------------------------------------------------------------------
# 2. Environment & History
# -----------------------------------------------------------------------------
export EDITOR="nvim"
export VISUAL="nvim"
[[ -t 0 ]] && export GPG_TTY="$(tty)"

if [[ "$OSTYPE" == darwin* ]]; then
    export NOTES_FILE="${NOTES_FILE:-$HOME/Library/Mobile Documents/com~apple~CloudDocs/Documents/notes.md}"
else
    export NOTES_FILE="${NOTES_FILE:-$HOME/notes.md}"
fi

export HISTFILE="${ZDOTDIR:-$HOME}/.zsh_history"
export HISTSIZE=100000
export SAVEHIST=100000
setopt INC_APPEND_HISTORY
setopt SHARE_HISTORY
setopt HIST_IGNORE_DUPS
setopt HIST_IGNORE_ALL_DUPS
setopt HIST_SAVE_NO_DUPS
setopt HIST_IGNORE_SPACE
setopt HIST_REDUCE_BLANKS

# -----------------------------------------------------------------------------
# 3. Vi Editing Mode
# -----------------------------------------------------------------------------
bindkey -v
export KEYTIMEOUT=1

# Ensure standard delete/kill keys work smoothly in vi insert mode
bindkey -M viins '^?' backward-delete-char
bindkey -M viins '^H' backward-delete-char
bindkey -M viins '^W' backward-kill-word
bindkey -M viins '^U' backward-kill-line

# Edit current command line in $EDITOR with Ctrl-e
autoload -Uz edit-command-line
zle -N edit-command-line
bindkey -M viins '^e' edit-command-line
bindkey -M vicmd '^e' edit-command-line

# Vi cursor shape indicator (block in normal mode, beam in insert mode)
function zle-keymap-select {
    if [[ ${KEYMAP} == vicmd ]] || [[ ${1:-} == 'block' ]]; then
        echo -ne '\e[2 q'
    elif [[ ${KEYMAP} == main ]] || [[ ${KEYMAP} == viins ]] || [[ -z ${KEYMAP} ]] || [[ ${1:-} == 'beam' ]]; then
        echo -ne '\e[6 q'
    fi
}
zle -N zle-keymap-select

function zle-line-init {
    echo -ne '\e[6 q'
}
zle -N zle-line-init

# -----------------------------------------------------------------------------
# 4. Fast Completion Init (24h cache)
# -----------------------------------------------------------------------------
autoload -Uz compinit
ZCOMPDUMP="${ZDOTDIR:-$HOME}/.zcompdump"
if [[ ! -f "$ZCOMPDUMP" ]] || [[ -n ${ZCOMPDUMP}(#qN.mh+24) ]]; then
    compinit -d "$ZCOMPDUMP"
else
    compinit -C -d "$ZCOMPDUMP"
fi

# Vi navigation in completion menu
zmodload zsh/complist
bindkey -M menuselect 'h' vi-backward-char
bindkey -M menuselect 'j' vi-down-line-or-history
bindkey -M menuselect 'k' vi-up-line-or-history
bindkey -M menuselect 'l' vi-forward-char

# -----------------------------------------------------------------------------
# 5. Sheldon Plugins
# -----------------------------------------------------------------------------
if command -v sheldon &>/dev/null; then
    eval "$(sheldon source)"
fi

# Re-bind autosuggest accept after zsh-autosuggestions loads
(( $+widgets[autosuggest-accept] )) && bindkey -M viins '^F' autosuggest-accept

# -----------------------------------------------------------------------------
# 6. FZF & fzf-tab Configuration
# -----------------------------------------------------------------------------
if command -v fd &>/dev/null; then
    export FZF_DEFAULT_COMMAND='fd --type f --hidden --follow --exclude .git'
    export FZF_CTRL_T_COMMAND="$FZF_DEFAULT_COMMAND"
elif command -v rg &>/dev/null; then
    export FZF_DEFAULT_COMMAND='rg --files --hidden --follow --glob "!.git/*"'
    export FZF_CTRL_T_COMMAND="$FZF_DEFAULT_COMMAND"
fi

zstyle ':completion:*:git-checkout:*' sort false
zstyle ':completion:*:descriptions' format '[%d]'
zstyle ':completion:*' list-colors "${(s.:.)LS_COLORS}"
zstyle ':completion:*' menu no

# -----------------------------------------------------------------------------
# 7. Binary Integrations (Mise, Zoxide, Starship, Atuin, Direnv)
# -----------------------------------------------------------------------------
if command -v mise &>/dev/null; then
    eval "$(mise activate zsh --shims)"
fi

if command -v zoxide &>/dev/null; then
    eval "$(zoxide init zsh --cmd cd)"
fi

if command -v starship &>/dev/null; then
    eval "$(starship init zsh)"
fi

if command -v atuin &>/dev/null; then
    eval "$(atuin init zsh --disable-up-arrow)"
fi

if command -v direnv &>/dev/null; then
    eval "$(direnv hook zsh)"
fi

# -----------------------------------------------------------------------------
# 8. Aliases
# -----------------------------------------------------------------------------
alias vim="nvim"
alias vi="nvim"
alias v="nvim"
alias g="git"
alias k="kubectl"
alias h="herdr"
alias c="EDITOR='nvim --clean' claude"
alias n="notes"
alias an="addnote"
alias vn="viewnotes"

# -----------------------------------------------------------------------------
# 9. Functions (Ported from Legacy Dotfiles)
# -----------------------------------------------------------------------------
addnote() {
    mkdir -p "$(dirname "$NOTES_FILE")"
    printf '\n## %s\n' "$(date)" >> "$NOTES_FILE"
    [[ $# -gt 0 ]] && printf '%s\n' "$*" >> "$NOTES_FILE"
}

notes() {
    addnote "$@"
    nvim "+normal Gi" +startinsert "$NOTES_FILE"
}

viewnotes() {
    nvim "+normal C-p" "$NOTES_FILE"
}

# Get the Kubernetes pod name matching app.kubernetes.io/name=<name> [namespace]
pn() {
    if [[ $# -eq 2 ]]; then
        kubectl get pod -l "app.kubernetes.io/name=$1" -n "$2" -o name
    elif [[ $# -eq 1 ]]; then
        kubectl get pod -l "app.kubernetes.io/name=$1" -o name
    else
        echo "Usage: pn <app-name> [namespace]" >&2
        return 1
    fi
}

# Switch to default branch (main/master), pull latest, switch back, and interactive rebase
refreb() {
    local current base
    current="$(git branch --show-current)"
    if git show-ref --verify --quiet refs/heads/main; then
        base="main"
    elif git show-ref --verify --quiet refs/heads/master; then
        base="master"
    else
        echo "Could not find local main or master branch" >&2
        return 1
    fi

    if [[ "$current" == "$base" ]]; then
        echo "Already on $base" >&2
        return 1
    fi

    git switch "$base" && git pull origin "$base" && git switch "$current" && git rebase -i "$base"
}

# Clear Neovim swap files
clear-swp() {
    rm -f "${XDG_STATE_HOME:-$HOME/.local/state}/nvim/swap/"* 2>/dev/null || true
    rm -f "$HOME/.local/share/nvim/swap/"* 2>/dev/null || true
}

# Print 24-bit true color gradient test
true-color-test() {
    awk 'BEGIN{
        s="/\\/\\/\\/\\/\\"; s=s s s s s s s s;
        for (colnum = 0; colnum<77; colnum++) {
            r = 255-(colnum*255/76);
            g = (colnum*510/76);
            b = (colnum*255/76);
            if (g>255) g = 510-g;
            printf "\033[48;2;%d;%d;%dm", r,g,b;
            printf "\033[38;2;%d;%d;%dm", 255-r,255-g,255-b;
            printf "%s\033[0m", substr(s,colnum+1,1);
        }
        printf "\n";
    }'
}

# -----------------------------------------------------------------------------
# 10. Local / Machine-Specific Overrides
# -----------------------------------------------------------------------------
[[ -f "$HOME/.zshrc.local" ]] && source "$HOME/.zshrc.local"
[[ -f "$HOME/.config/zsh/private-config.zsh" ]] && source "$HOME/.config/zsh/private-config.zsh"
