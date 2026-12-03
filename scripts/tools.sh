#!/usr/bin/env bash
set -euo pipefail

mkdir -p "$HOME/.local/bin"
if [[ "$(uname -s)" == "Darwin" ]] && ! command -v brew &>/dev/null; then
    eval "$(/opt/homebrew/bin/brew shellenv 2>/dev/null || /usr/local/bin/brew shellenv 2>/dev/null || true)"
fi
export PATH="$HOME/.local/share/mise/shims:$HOME/.local/bin:$PATH"

run_root() {
    if [[ ${EUID:-$(id -u)} -eq 0 ]]; then
        "$@"
    elif command -v sudo &>/dev/null; then
        sudo "$@"
    else
        echo "Error: Root or sudo privileges required to run: $*" >&2
        exit 1
    fi
}

# Install/sync all runtimes, CLI tools, and LSP servers declared in ~/.config/mise/config.toml
if command -v mise &>/dev/null; then
    echo "Installing/updating mise toolchains, CLI tools, and LSPs..."
    mise install -y
fi

# Custom tools not in mise registry
if ! command -v herdr &>/dev/null; then
    echo "Installing herdr..."
    curl -fsSL https://herdr.dev/install.sh | sh
fi

if ! command -v pi &>/dev/null; then
    if [[ -x "$HOME/.pi/bin/pi" ]]; then
        ln -sf "$HOME/.pi/bin/pi" "$HOME/.local/bin/pi"
    else
        echo "Installing pi..."
        curl -fsSL https://pi.dev/install.sh | bash || \
            echo "Warning: Could not install pi automatically. See https://pi.dev"
        [[ -x "$HOME/.pi/bin/pi" ]] && ln -sf "$HOME/.pi/bin/pi" "$HOME/.local/bin/pi"
    fi
fi

if ! command -v agy &>/dev/null; then
    echo "Installing agy (Antigravity CLI)..."
    curl -fsSL https://antigravity.google/cli/install.sh | bash || \
        echo "Warning: Could not install agy automatically. See https://antigravity.google"
fi

# Pre-sync Sheldon Zsh plugins
if command -v sheldon &>/dev/null; then
    echo "Syncing Sheldon Zsh plugins..."
    sheldon source >/dev/null 2>&1 || true
fi

# Set Zsh as default login shell if not already set
set_default_shell_zsh() {
    local zsh_path current_shell
    zsh_path="$(command -v zsh || true)"
    [[ -n "$zsh_path" ]] || return 0

    if command -v getent &>/dev/null; then
        current_shell="$(getent passwd "$USER" | cut -d: -f7)"
    elif command -v dscl &>/dev/null; then
        current_shell="$(dscl . -read "/Users/$USER" UserShell 2>/dev/null | awk '{print $2}')"
    else
        current_shell="${SHELL:-}"
    fi

    [[ "$(basename "${current_shell:-}")" == "zsh" ]] && return 0

    if [[ ${EUID:-$(id -u)} -ne 0 ]] && [[ ! -t 0 ]] && ! sudo -n true 2>/dev/null; then
        echo "Note: Non-interactive shell without passwordless sudo; run manually: chsh -s $zsh_path"
        return 0
    fi

    if [[ -f /etc/shells ]] && ! grep -qxF "$zsh_path" /etc/shells; then
        echo "$zsh_path" | run_root tee -a /etc/shells >/dev/null
    fi

    echo "Setting default login shell to $zsh_path for $USER..."
    run_root chsh -s "$zsh_path" "$USER" || \
        echo "Warning: Could not change default shell automatically. Run: chsh -s $zsh_path"
}

set_default_shell_zsh
