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

is_podman_docker_shim() {
    local docker_bin
    docker_bin="$(command -v docker 2>/dev/null || true)"
    [[ -n "$docker_bin" && -r "$docker_bin" ]] || return 1
    [[ "$(head -c 2 "$docker_bin" 2>/dev/null)" == "#!" ]] && \
        grep -qE 'exec[[:space:]]+([^[:space:]]*/)?podman([[:space:]]|$)' "$docker_bin" 2>/dev/null
}

existing_container_runtime() {
    if command -v docker &>/dev/null && ! is_podman_docker_shim; then
        echo "docker"
        return 0
    fi
    if command -v dockerd &>/dev/null; then
        echo "dockerd"
        return 0
    fi
    if command -v nerdctl &>/dev/null; then
        echo "nerdctl"
        return 0
    fi
    if command -v colima &>/dev/null; then
        echo "colima"
        return 0
    fi
    if command -v orbctl &>/dev/null || command -v orb &>/dev/null || [[ -d "/Applications/OrbStack.app" || -d "$HOME/Applications/OrbStack.app" ]]; then
        echo "orbstack"
        return 0
    fi
    if command -v limactl &>/dev/null; then
        echo "lima"
        return 0
    fi
    if command -v finch &>/dev/null; then
        echo "finch"
        return 0
    fi
    if [[ "$OS" == "Darwin" ]]; then
        if [[ -d "/Applications/Docker.app" || -d "$HOME/Applications/Docker.app" || -x "$HOME/.docker/bin/docker" || -S "$HOME/.docker/run/docker.sock" ]]; then
            echo "Docker Desktop"
            return 0
        fi
        if [[ -S "$HOME/.orbstack/run/docker.sock" ]]; then
            echo "orbstack"
            return 0
        fi
        if [[ -d "/Applications/Rancher Desktop.app" || -d "$HOME/Applications/Rancher Desktop.app" || -S "$HOME/.rd/docker.sock" ]]; then
            echo "Rancher Desktop"
            return 0
        fi
    fi
    if [[ -S /var/run/docker.sock ]] && ! command -v podman &>/dev/null; then
        echo "docker.sock"
        return 0
    fi
    return 1
}

install_podman_compose_v2() {
    local compose_version="v2.40.3"
    local dest="$HOME/.local/bin/docker-compose"

    local candidate
    for candidate in "$(command -v docker-compose 2>/dev/null || true)" "$dest" /usr/libexec/docker/cli-plugins/docker-compose; do
        if [[ -n "$candidate" && -x "$candidate" ]] && "$candidate" version --short 2>/dev/null | grep -qE '^v?2\.'; then
            return 0
        fi
    done

    local os arch
    case "$OS" in
        Linux) os="linux" ;;
        Darwin) os="darwin" ;;
        *) return 0 ;;
    esac
    case "$(uname -m)" in
        x86_64|amd64) arch="x86_64" ;;
        aarch64|arm64) arch="aarch64" ;;
        *)
            echo "Warning: Unsupported architecture '$(uname -m)' for docker-compose binary."
            return 0
            ;;
    esac

    local asset="docker-compose-${os}-${arch}"
    local base_url="https://github.com/docker/compose/releases/download/${compose_version}"
    local tmp_dir
    tmp_dir="$(mktemp -d)"

    echo "Installing Docker Compose ${compose_version} to ${dest}..."
    if curl -fsSL "${base_url}/${asset}" -o "${tmp_dir}/${asset}" && \
       curl -fsSL "${base_url}/${asset}.sha256" -o "${tmp_dir}/${asset}.sha256"; then
        local expected actual
        expected="$(awk '{print $1}' "${tmp_dir}/${asset}.sha256")"
        if command -v sha256sum &>/dev/null; then
            actual="$(sha256sum "${tmp_dir}/${asset}" | awk '{print $1}')"
        elif command -v shasum &>/dev/null; then
            actual="$(shasum -a 256 "${tmp_dir}/${asset}" | awk '{print $1}')"
        else
            actual="$expected"
        fi

        if [[ -n "$expected" && "$actual" == "$expected" ]]; then
            mkdir -p "$HOME/.local/bin"
            chmod +x "${tmp_dir}/${asset}"
            mv "${tmp_dir}/${asset}" "$dest"
        else
            echo "Warning: Checksum mismatch for ${asset}; skipping docker-compose install." >&2
        fi
    else
        echo "Warning: Could not download Docker Compose ${compose_version}." >&2
    fi
    rm -rf "$tmp_dir"
}

configure_podman_linux() {
    command -v podman &>/dev/null || return 0

    if [[ ! -e /etc/containers/nodocker ]]; then
        run_root mkdir -p /etc/containers
        run_root touch /etc/containers/nodocker
    fi

    if [[ ${EUID:-$(id -u)} -ne 0 && -d /run/systemd/system ]] && command -v systemctl &>/dev/null; then
        if systemctl --user cat podman.socket &>/dev/null; then
            if ! systemctl --user is-enabled --quiet podman.socket || ! systemctl --user is-active --quiet podman.socket; then
                echo "Enabling and starting rootless podman.socket..."
                systemctl --user enable --now podman.socket || \
                    echo "Warning: Could not enable/start user podman.socket. Run: systemctl --user enable --now podman.socket"
            fi
        fi
    fi

    if [[ ${EUID:-$(id -u)} -ne 0 && -f /etc/subuid ]] && ! grep -q "^${USER}:" /etc/subuid; then
        echo "Warning: No /etc/subuid entry for $USER; rootless Podman may require: sudo usermod --add-subuids 100000-165535 --add-subgids 100000-165535 $USER"
    fi

    install_podman_compose_v2
}

configure_podman_macos() {
    command -v podman &>/dev/null || return 0

    if ! command -v docker &>/dev/null && [[ ! -e "$HOME/.local/bin/docker" ]]; then
        mkdir -p "$HOME/.local/bin"
        cat > "$HOME/.local/bin/docker" <<'EOF'
#!/bin/sh
exec podman "$@"
EOF
        chmod +x "$HOME/.local/bin/docker"
    fi

    if ! podman machine list --format '{{.Name}}' 2>/dev/null | grep -q .; then
        echo "Initializing default Podman machine..."
        podman machine init || {
            echo "Warning: Could not initialize Podman machine. Run: podman machine init && podman machine start"
            return 0
        }
    fi
    if ! podman machine list --format '{{.Running}}' 2>/dev/null | grep -qi '^true$'; then
        echo "Starting Podman machine..."
        podman machine start || \
            echo "Warning: Could not start Podman machine. Run: podman machine start"
    fi

    install_podman_compose_v2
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

    EXISTING_RUNTIME="$(existing_container_runtime || true)"

    for f in git curl wget xz zsh; do
        brew list --formula "$f" &>/dev/null || brew install "$f"
    done
    if [[ -n "$EXISTING_RUNTIME" ]]; then
        echo "Container runtime already present ($EXISTING_RUNTIME); skipping Podman setup."
    else
        command -v podman &>/dev/null || brew list --formula podman &>/dev/null || brew install podman
        configure_podman_macos
    fi

    if [[ "$HEADLESS" == "0" ]]; then
        if [[ ! -d "/Applications/Ghostty.app" ]] && ! brew list --cask ghostty &>/dev/null; then
            brew install --cask ghostty
        fi
        brew list --cask font-iosevka-nerd-font &>/dev/null || brew install --cask font-iosevka-nerd-font
    fi
    brew list --cask 1password-cli &>/dev/null || brew install --cask 1password-cli
elif [[ "$OS" == "Linux" ]]; then
    EXISTING_RUNTIME="$(existing_container_runtime || true)"
    mdns_changed=0
    if command -v apt-get &>/dev/null; then
        pkgs=(git curl wget tar unzip xz-utils fontconfig zsh build-essential gnupg ca-certificates avahi-daemon libnss-mdns avahi-utils)
        [[ -z "$EXISTING_RUNTIME" ]] && pkgs+=(podman podman-docker)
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
        [[ -z "$EXISTING_RUNTIME" ]] && pkgs+=(podman podman-docker)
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
    if [[ -n "$EXISTING_RUNTIME" ]]; then
        echo "Container runtime already present ($EXISTING_RUNTIME); skipping Podman setup."
    else
        configure_podman_linux
    fi

    install_1password_cli_linux

    if [[ "$HEADLESS" == "0" ]]; then
        install_ghostty_linux
        install_nerd_font_linux
    fi
fi
