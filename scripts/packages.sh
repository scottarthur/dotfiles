#!/usr/bin/env bash
set -euo pipefail

OS="$(uname -s)"
HEADLESS="${DOTFILES_HEADLESS:-0}"
if [[ "$OS" == "Linux" && -z "${DISPLAY:-}" && -z "${WAYLAND_DISPLAY:-}" ]]; then
    HEADLESS=1
fi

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

install_nerd_font_linux() {
    local font_dir="$HOME/.local/share/fonts"
    if [[ -d "$font_dir" ]] && find "$font_dir" -iname "*Iosevka*Nerd*" 2>/dev/null | grep -q .; then
        return 0
    fi

    echo "Installing Iosevka Nerd Font..."
    mkdir -p "$font_dir"
    local tmp_dir font_url
    tmp_dir=$(mktemp -d)
    font_url="https://github.com/ryanoasis/nerd-fonts/releases/latest/download/Iosevka.tar.xz"

    curl -fsSL "$font_url" -o "$tmp_dir/Iosevka.tar.xz"
    tar -xf "$tmp_dir/Iosevka.tar.xz" -C "$font_dir"
    rm -rf "$tmp_dir"
    command -v fc-cache &>/dev/null && fc-cache -f "$font_dir" &>/dev/null || true
}

install_ghostty_linux() {
    command -v ghostty &>/dev/null && return 0
    echo "Installing Ghostty..."
    if command -v apt-get &>/dev/null; then
        if apt-cache show ghostty &>/dev/null && run_root apt-get install -y ghostty; then
            return 0
        fi
        local tmp_dir
        tmp_dir=$(mktemp -d)
        (cd "$tmp_dir" && /bin/bash -c "$(curl -fsSL https://raw.githubusercontent.com/mkasberg/ghostty-ubuntu/HEAD/install.sh)") || true
        rm -rf "$tmp_dir"
    elif command -v dnf &>/dev/null; then
        if ! run_root dnf install -y ghostty 2>/dev/null; then
            run_root dnf copr enable -y scottames/ghostty || true
            run_root dnf install -y ghostty || echo "Warning: Could not install Ghostty. See https://ghostty.org"
        fi
    fi
}

if [[ "$OS" == "Darwin" ]]; then
    if ! command -v brew &>/dev/null; then
        eval "$(/opt/homebrew/bin/brew shellenv 2>/dev/null || /usr/local/bin/brew shellenv 2>/dev/null || true)"
    fi
    if ! command -v brew &>/dev/null; then
        echo "Installing Homebrew..."
        /bin/bash -c "$(curl -fsSL https://raw.githubusercontent.com/Homebrew/install/HEAD/install.sh)"
        eval "$(/opt/homebrew/bin/brew shellenv 2>/dev/null || /usr/local/bin/brew shellenv 2>/dev/null || true)"
    fi

    for f in git curl wget xz zsh; do
        brew list --formula "$f" &>/dev/null || brew install "$f"
    done

    if [[ "$HEADLESS" == "0" ]]; then
        if [[ ! -d "/Applications/Ghostty.app" ]] && ! brew list --cask ghostty &>/dev/null; then
            brew install --cask ghostty
        fi
        brew list --cask font-iosevka-nerd-font &>/dev/null || brew install --cask font-iosevka-nerd-font
    fi
    brew list --cask 1password-cli &>/dev/null || brew install --cask 1password-cli
elif [[ "$OS" == "Linux" ]]; then
    if command -v apt-get &>/dev/null; then
        pkgs=(git curl wget tar unzip xz-utils fontconfig zsh build-essential)
        [[ "$HEADLESS" == "0" ]] && pkgs+=(xclip wl-clipboard)
        missing=()
        for p in "${pkgs[@]}"; do
            dpkg -s "$p" &>/dev/null || missing+=("$p")
        done
        if [[ ${#missing[@]} -gt 0 ]]; then
            echo "Installing apt packages: ${missing[*]}..."
            run_root apt-get update
            run_root apt-get install -y "${missing[@]}"
        fi
        if ! command -v op &>/dev/null && apt-cache show 1password-cli &>/dev/null; then
            run_root apt-get install -y 1password-cli
        fi
    elif command -v dnf &>/dev/null; then
        pkgs=(git curl wget tar unzip xz fontconfig zsh gcc gcc-c++ make)
        [[ "$HEADLESS" == "0" ]] && pkgs+=(xclip wl-clipboard)
        missing=()
        for p in "${pkgs[@]}"; do
            rpm -q "$p" &>/dev/null || missing+=("$p")
        done
        if [[ ${#missing[@]} -gt 0 ]]; then
            echo "Installing dnf packages: ${missing[*]}..."
            run_root dnf install -y "${missing[@]}"
        fi
        if ! command -v op &>/dev/null; then
            run_root dnf install -y 1password-cli || echo "Warning: Could not install 1password-cli. See https://developer.1password.com/docs/cli/get-started/"
        fi
    fi

    if [[ "$HEADLESS" == "0" ]]; then
        install_ghostty_linux
        install_nerd_font_linux
    fi
fi
