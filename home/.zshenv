# Minimal non-interactive Zsh environment
# Note: PATH and Homebrew setup live in .zshrc so macOS /etc/zprofile path_helper
# does not reorder PATH after .zshenv.
export EDITOR="nvim"
export VISUAL="nvim"
export GOPATH="${GOPATH:-$HOME/go}"
export GOBIN="$GOPATH/bin"

# Ensure non-interactive zsh (e.g. agents, scripts) resolves local, Go, and mise-managed tools
if [[ -d "$HOME/.local/bin" && ":$PATH:" != *":$HOME/.local/bin:"* ]]; then
    export PATH="$HOME/.local/bin:$PATH"
fi
if [[ -d "$GOBIN" && ":$PATH:" != *":$GOBIN:"* ]]; then
    export PATH="$GOBIN:$PATH"
fi
if [[ -d "$HOME/.local/share/mise/shims" && ":$PATH:" != *":$HOME/.local/share/mise/shims:"* ]]; then
    export PATH="$HOME/.local/share/mise/shims:$PATH"
fi

# Point Docker-compatible tools (docker-compose, testcontainers, etc.) to rootless Podman socket on Linux
if [[ "$OSTYPE" == linux* && -z "${DOCKER_HOST:-}" && -n "${XDG_RUNTIME_DIR:-}" && -S "${XDG_RUNTIME_DIR}/podman/podman.sock" ]]; then
    export DOCKER_HOST="unix://${XDG_RUNTIME_DIR}/podman/podman.sock"
fi
