#!/usr/bin/env bash
set -euo pipefail

REPO_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
SRC_ROOT="$REPO_DIR/home"
CHECK_ONLY=0
[[ "${1:-}" == "--check" ]] && CHECK_ONLY=1

OS="$(uname -s)"
HEADLESS="${DOTFILES_HEADLESS:-0}"
if [[ "$OS" == "Linux" && -z "${DISPLAY:-}" && -z "${WAYLAND_DISPLAY:-}" ]]; then
    HEADLESS=1
fi

drift=0
while IFS= read -r -d '' src; do
    rel="${src#"$SRC_ROOT/"}"

    # OS / headless exclusions
    if [[ "$OS" == "Darwin" && "$rel" == .config/environment.d/* ]]; then
        continue
    fi
    if [[ "$HEADLESS" == "1" && "$rel" == .config/ghostty/* ]]; then
        continue
    fi

    dest="$HOME/$rel"

    if [[ -L "$dest" && "$(readlink "$dest")" == "$src" ]]; then
        [[ "$CHECK_ONLY" == "1" ]] && echo "ok      ~/$rel"
        continue
    fi

    if [[ "$CHECK_ONLY" == "1" ]]; then
        echo "drift   ~/$rel -> $src"
        drift=1
        continue
    fi

    mkdir -p "$(dirname "$dest")"

    if [[ -e "$dest" && ! -L "$dest" ]]; then
        if ! cmp -s "$src" "$dest"; then
            backup="${dest}.bak.$(date +%Y%m%d%H%M%S)"
            mv "$dest" "$backup"
            echo "backed up ~/$rel -> $backup"
        else
            rm -f "$dest"
        fi
    elif [[ -L "$dest" ]]; then
        rm -f "$dest"
    fi

    ln -s "$src" "$dest"
    echo "linked  ~/$rel -> $src"
done < <(find "$SRC_ROOT" -type f -print0 | sort -z)

if [[ "$CHECK_ONLY" == "1" ]]; then
    exit "$drift"
fi

# Ensure login POSIX/bash shells put mise shims on PATH without clobbering ~/.profile
if [[ -f "$HOME/.profile" ]] && ! grep -q '\.local/share/mise/shims' "$HOME/.profile"; then
    cat <<'EOF' >> "$HOME/.profile"

# mise shims (dynamic per-directory runtime & tool resolution)
if [ -d "$HOME/.local/share/mise/shims" ]; then
    case ":$PATH:" in
        *":$HOME/.local/share/mise/shims:"*) ;;
        *) export PATH="$HOME/.local/share/mise/shims:$PATH" ;;
    esac
fi
EOF
    echo "updated ~/.profile with mise shims"
fi
