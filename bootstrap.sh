#!/usr/bin/env bash
set -euo pipefail

# =============================================================================
# Zero-Prerequisite Bootstrap
# Installs mise if missing, trusts this repo's mise.toml, and runs:
#   mise run apply
# =============================================================================

SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"

mkdir -p "$HOME/.local/bin"
if [[ ":$PATH:" != *":$HOME/.local/bin:"* ]]; then
    export PATH="$HOME/.local/bin:$PATH"
fi

if [[ "$(uname -s)" == "Darwin" ]] && ! command -v brew &>/dev/null; then
    eval "$(/opt/homebrew/bin/brew shellenv 2>/dev/null || /usr/local/bin/brew shellenv 2>/dev/null || true)"
fi

if ! command -v mise &>/dev/null; then
    echo "Installing mise..."
    curl -fsSL https://mise.run | sh
fi

cd "$SCRIPT_DIR"
mise trust "$SCRIPT_DIR/mise.toml"
exec mise run apply "$@"
