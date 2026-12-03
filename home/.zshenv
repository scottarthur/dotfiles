# Minimal non-interactive Zsh environment
# Note: PATH and Homebrew setup live in .zshrc so macOS /etc/zprofile path_helper
# does not reorder PATH after .zshenv.
export EDITOR="nvim"
export VISUAL="nvim"
export GOPATH="${GOPATH:-$HOME/go}"
export GOBIN="$GOPATH/bin"

# Ensure non-interactive zsh (e.g. agents, scripts) resolves mise-managed & Go tools
if [[ -d "$GOBIN" && ":$PATH:" != *":$GOBIN:"* ]]; then
    export PATH="$GOBIN:$PATH"
fi
if [[ -d "$HOME/.local/share/mise/shims" && ":$PATH:" != *":$HOME/.local/share/mise/shims:"* ]]; then
    export PATH="$HOME/.local/share/mise/shims:$PATH"
fi
