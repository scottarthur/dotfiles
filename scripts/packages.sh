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

configure_mdns_linux() {
    local mdns_changed="${1:-0}"

    if [[ -d /run/systemd/system ]] && command -v systemctl &>/dev/null; then
        if systemctl cat avahi-daemon.service &>/dev/null; then
            if ! systemctl is-enabled --quiet avahi-daemon || ! systemctl is-active --quiet avahi-daemon; then
                echo "Enabling and starting avahi-daemon..."
                run_root systemctl enable --now avahi-daemon
                mdns_changed=1
            fi
        fi
    fi

    if [[ "$mdns_changed" == "1" ]]; then
        if [[ -d /run/systemd/system ]] && command -v firewall-cmd &>/dev/null && systemctl is-active --quiet firewalld; then
            if ! run_root firewall-cmd --query-service=mdns &>/dev/null || ! run_root firewall-cmd --permanent --query-service=mdns &>/dev/null; then
                echo "Allowing mDNS through firewalld..."
                (run_root firewall-cmd --add-service=mdns --permanent >/dev/null && run_root firewall-cmd --reload >/dev/null) || \
                    echo "Warning: Could not allow mDNS in firewalld."
            fi
        elif command -v ufw &>/dev/null && grep -q '^ENABLED=yes' /etc/ufw/ufw.conf 2>/dev/null; then
            if ! run_root ufw status 2>/dev/null | grep -qiE '(^|[^0-9])5353/udp\b.*\bALLOW\b|\bmdns\b.*\bALLOW\b'; then
                echo "Allowing mDNS (5353/udp) through ufw..."
                run_root ufw allow 5353/udp comment 'mDNS' >/dev/null || \
                    echo "Warning: Could not allow mDNS in ufw."
            fi
        fi
    fi

    if [[ -f /etc/nsswitch.conf ]] && ! grep -qE '^hosts:.*mdns' /etc/nsswitch.conf; then
        echo "Warning: /etc/nsswitch.conf hosts line does not reference mdns; .local name resolution may require manual setup."
    fi
}

install_1password_cli_linux() {
    command -v op &>/dev/null && return 0
    echo "Installing 1Password CLI..."
    if command -v apt-get &>/dev/null; then
        local arch tmp_key
        arch="$(dpkg --print-architecture)"
        if [[ ! -f /etc/apt/sources.list.d/1password.list ]] && ! apt-cache show 1password-cli &>/dev/null; then
            tmp_key="$(mktemp)"
            trap 'rm -f "${tmp_key:-}"' RETURN
            curl -fsSL https://downloads.1password.com/linux/keys/1password.asc -o "$tmp_key"
            run_root mkdir -p /usr/share/keyrings /etc/debsig/policies/AC2D62742012EA22 /usr/share/debsig/keyrings/AC2D62742012EA22
            run_root gpg --batch --yes --dearmor --output /usr/share/keyrings/1password-archive-keyring.gpg "$tmp_key"
            printf 'deb [arch=%s signed-by=/usr/share/keyrings/1password-archive-keyring.gpg] https://downloads.1password.com/linux/debian/%s stable main\n' "$arch" "$arch" | \
                run_root tee /etc/apt/sources.list.d/1password.list >/dev/null
            curl -fsSL https://downloads.1password.com/linux/debian/debsig/1password.pol | \
                run_root tee /etc/debsig/policies/AC2D62742012EA22/1password.pol >/dev/null
            run_root gpg --batch --yes --dearmor --output /usr/share/debsig/keyrings/AC2D62742012EA22/debsig.gpg "$tmp_key"
            run_root chmod 644 \
                /usr/share/keyrings/1password-archive-keyring.gpg \
                /usr/share/debsig/keyrings/AC2D62742012EA22/debsig.gpg \
                /etc/debsig/policies/AC2D62742012EA22/1password.pol \
                /etc/apt/sources.list.d/1password.list
        fi
        run_root apt-get update
        run_root apt-get install -y 1password-cli
    elif command -v dnf &>/dev/null; then
        if [[ ! -f /etc/yum.repos.d/1password.repo ]]; then
            run_root rpm --import https://downloads.1password.com/linux/keys/1password.asc
            run_root tee /etc/yum.repos.d/1password.repo >/dev/null <<'EOF'
[1password]
name=1Password Stable Channel
baseurl=https://downloads.1password.com/linux/rpm/stable/$basearch
enabled=1
gpgcheck=1
gpgkey=https://downloads.1password.com/linux/keys/1password.asc
EOF
        fi
        run_root dnf install -y 1password-cli
    else
        echo "Warning: Unsupported package manager for 1password-cli. See https://developer.1password.com/docs/cli/get-started/"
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
    mdns_changed=0
    if command -v apt-get &>/dev/null; then
        pkgs=(git curl wget tar unzip xz-utils fontconfig zsh build-essential gnupg ca-certificates avahi-daemon libnss-mdns avahi-utils)
        [[ "$HEADLESS" == "0" ]] && pkgs+=(xclip wl-clipboard)
        missing=()
        for p in "${pkgs[@]}"; do
            if ! dpkg-query -W -f='${Status}\n' "$p" 2>/dev/null | grep -qx 'install ok installed'; then
                missing+=("$p")
            fi
        done
        if [[ ${#missing[@]} -gt 0 ]]; then
            echo "Installing apt packages: ${missing[*]}..."
            run_root apt-get update
            run_root apt-get install -y "${missing[@]}"
            for p in "${missing[@]}"; do
                case "$p" in
                    avahi-daemon|libnss-mdns|avahi-utils) mdns_changed=1 ;;
                esac
            done
        fi
    elif command -v dnf &>/dev/null; then
        pkgs=(git curl wget tar unzip xz fontconfig zsh gcc gcc-c++ make avahi nss-mdns avahi-tools)
        [[ "$HEADLESS" == "0" ]] && pkgs+=(xclip wl-clipboard)
        missing=()
        for p in "${pkgs[@]}"; do
            rpm -q "$p" &>/dev/null || missing+=("$p")
        done
        if [[ ${#missing[@]} -gt 0 ]]; then
            echo "Installing dnf packages: ${missing[*]}..."
            run_root dnf install -y "${missing[@]}"
            for p in "${missing[@]}"; do
                case "$p" in
                    avahi|nss-mdns|avahi-tools) mdns_changed=1 ;;
                esac
            done
        fi
    fi

    configure_mdns_linux "$mdns_changed"

    install_1password_cli_linux

    if [[ "$HEADLESS" == "0" ]]; then
        install_ghostty_linux
        install_nerd_font_linux
    fi
fi
