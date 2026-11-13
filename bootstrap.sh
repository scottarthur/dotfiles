#!/usr/bin/env bash
set -euo pipefail

# =============================================================================
# Optional Zero-Prerequisite Bootstrap
# Installs chezmoi if not already installed, then runs:
#   chezmoi init --source <repo> --apply
# =============================================================================

SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"

mkdir -p "$HOME/.local/bin"
if [[ ":$PATH:" != *":$HOME/.local/bin:"* ]]; then
    export PATH="$HOME/.local/bin:$PATH"
fi

install_chezmoi() {
    if command -v chezmoi &>/dev/null; then
        return 0
    fi

    case "$(uname -s)" in
        Darwin)
            if ! command -v brew &>/dev/null; then
                eval "$(/opt/homebrew/bin/brew shellenv 2>/dev/null || /usr/local/bin/brew shellenv 2>/dev/null || true)"
            fi
            if command -v brew &>/dev/null; then
                brew install chezmoi
                return 0
            fi
            ;;
        Linux)
            if command -v apt-get &>/dev/null && apt-cache show chezmoi &>/dev/null; then
                sudo apt-get update && sudo apt-get install -y chezmoi
                return 0
            elif command -v dnf &>/dev/null; then
                sudo dnf install -y chezmoi && return 0 || true
            fi
            ;;
    esac

    echo "Installing chezmoi to $HOME/.local/bin..."
    sh -c "$(curl -fsLS get.chezmoi.io)" -- -b "$HOME/.local/bin"
}

install_chezmoi
exec chezmoi init --source "$SCRIPT_DIR" --apply "$@"
