# Minimal non-interactive Zsh environment
# Note: PATH and Homebrew setup live in .zshrc so macOS /etc/zprofile path_helper
# does not reorder PATH after .zshenv.
export EDITOR="nvim"
export VISUAL="nvim"

# Ensure non-interactive zsh (e.g. agents, scripts) resolves mise-managed tools
if [[ -d "$HOME/.local/share/mise/shims" && ":$PATH:" != *":$HOME/.local/share/mise/shims:"* ]]; then
    export PATH="$HOME/.local/share/mise/shims:$PATH"
fi
