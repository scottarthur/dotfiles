#!/usr/bin/env bash
set -euo pipefail

export PATH="$HOME/.local/share/mise/shims:$HOME/.local/bin:$PATH"

SSH_DIR="${SSH_DIR:-$HOME/.ssh}"
SSH_KEY_PATH="${SSH_KEY_PATH:-$SSH_DIR/id_ed25519}"
OP_SSH_ITEM="${OP_SSH_ITEM:-Homelab}"
OP_SSH_VAULT="${OP_SSH_VAULT:-Private}"

KEY_INSTALLED=0
EXISTING_KEY_FILES=()
TMP_PRIV=""
TMP_PUB=""

cleanup_tmp_keys() {
    rm -f "${TMP_PRIV:-}" "${TMP_PUB:-}"
}
trap cleanup_tmp_keys EXIT

is_ssh_key_file() {
    local file="$1"
    [[ -d "$file" ]] && return 1
    [[ -f "$file" || -L "$file" ]] || return 1

    local base
    base="$(basename "$file")"

    if [[ "$base" == .* ]]; then
        case "$file" in
            "$SSH_KEY_PATH"|"${SSH_KEY_PATH}.pub"|"${SSH_KEY_PATH}-cert.pub")
                return 0
                ;;
            *)
                return 1
                ;;
        esac
    fi

    case "$base" in
        config|known_hosts|known_hosts.old|authorized_keys|authorized_keys2|environment|rc)
            return 1
            ;;
    esac

    case "$file" in
        "$SSH_KEY_PATH"|"${SSH_KEY_PATH}.pub"|"${SSH_KEY_PATH}-cert.pub")
            return 0
            ;;
    esac

    case "$base" in
        *.pub|id_*|identity)
            return 0
            ;;
    esac

    if [[ -f "$file" && -r "$file" ]]; then
        local first_line=""
        IFS= read -r first_line < "$file" || true
        case "$first_line" in
            "-----BEGIN "*"PRIVATE KEY-----"*|"SSH PRIVATE KEY FILE FORMAT"*|"PuTTY-User-Key-File-"*)
                return 0
                ;;
        esac
    fi

    return 1
}

collect_existing_key_files() {
    local skip_target="${1:-0}"
    EXISTING_KEY_FILES=()

    if [[ -d "$SSH_DIR" ]]; then
        local file
        for file in "$SSH_DIR"/*; do
            [[ -e "$file" || -L "$file" ]] || continue
            if [[ "$skip_target" == "1" ]] && [[ "$file" == "$SSH_KEY_PATH" || "$file" == "${SSH_KEY_PATH}.pub" ]]; then
                continue
            fi
            if is_ssh_key_file "$file"; then
                EXISTING_KEY_FILES+=("$file")
            fi
        done
    fi

    if [[ "$skip_target" != "1" ]] && [[ "$(dirname "$SSH_KEY_PATH")" != "$SSH_DIR" ]]; then
        local target
        for target in "$SSH_KEY_PATH" "${SSH_KEY_PATH}.pub" "${SSH_KEY_PATH}-cert.pub"; do
            if [[ -e "$target" || -L "$target" ]]; then
                EXISTING_KEY_FILES+=("$target")
            fi
        done
    fi
}

backup_existing_keypairs() {
    local skip_target="${1:-0}"
    collect_existing_key_files "$skip_target"

    if [[ ${#EXISTING_KEY_FILES[@]} -eq 0 ]]; then
        return 0
    fi

    local timestamp backup_dir suffix
    timestamp="$(date +%Y%m%d-%H%M%S)"
    backup_dir="$SSH_DIR/backup-$timestamp"
    suffix=1
    while [[ -e "$backup_dir" ]]; do
        backup_dir="$SSH_DIR/backup-$timestamp-$suffix"
        suffix=$((suffix + 1))
    done

    mkdir -p "$backup_dir"
    chmod 700 "$backup_dir"

    echo "Moving existing SSH key files out of the way to $backup_dir:"
    local file base dest
    for file in "${EXISTING_KEY_FILES[@]}"; do
        base="$(basename "$file")"
        dest="$backup_dir/$base"
        if [[ -e "$dest" || -L "$dest" ]]; then
            dest="$backup_dir/${base}.custom"
            local n=1
            while [[ -e "$dest" || -L "$dest" ]]; do
                dest="$backup_dir/${base}.custom-$n"
                n=$((n + 1))
            done
        fi
        mv "$file" "$dest"
        echo "  - $base"
    done
}

confirm_ssh_install() {
    if [[ -n "${DOTFILES_INSTALL_SSH_KEY:-}" ]]; then
        case "$DOTFILES_INSTALL_SSH_KEY" in
            1|[yY]|[yY][eE][sS]|[tT][rR][uU][eE])
                return 0
                ;;
            0|[nN]|[nN][oO]|[fF][aA][lL][sS][eE])
                echo "Skipping '$OP_SSH_ITEM' SSH keypair install."
                return 1
                ;;
            *)
                echo "Warning: Unrecognized DOTFILES_INSTALL_SSH_KEY='$DOTFILES_INSTALL_SSH_KEY'; ignoring." >&2
                ;;
        esac
    fi

    if [[ ! -t 0 ]]; then
        if [[ -n "${OP_SERVICE_ACCOUNT_TOKEN:-}" || ( -n "${OP_CONNECT_HOST:-}" && -n "${OP_CONNECT_TOKEN:-}" ) ]]; then
            return 0
        fi
        echo "Note: Non-interactive shell; skipping '$OP_SSH_ITEM' SSH keypair install. Run 'mise run ssh' interactively to install."
        return 1
    fi

    collect_existing_key_files 0
    if [[ ${#EXISTING_KEY_FILES[@]} -gt 0 ]]; then
        echo "Existing SSH key files found in $SSH_DIR; they will be moved to a backup directory if you proceed."
    fi

    local reply=""
    if ! read -r -p "Install the '$OP_SSH_ITEM' SSH keypair from 1Password into $SSH_KEY_PATH? [y/N] " reply; then
        echo
    fi
    case "$reply" in
        [yY]|[yY][eE][sS])
            return 0
            ;;
        *)
            echo "Skipping '$OP_SSH_ITEM' SSH keypair install."
            return 1
            ;;
    esac
}

fetch_from_1password() {
    if ! command -v op &>/dev/null; then
        echo "Note: 1Password CLI (op) not found; skipping SSH key install."
        return 0
    fi

    # Authenticate with 1Password (check configured accounts BEFORE calling `op vault list`,
    # because `op vault list` itself prompts on /dev/tty when 0 accounts are configured)
    if [[ -n "${OP_SERVICE_ACCOUNT_TOKEN:-}" || ( -n "${OP_CONNECT_HOST:-}" && -n "${OP_CONNECT_TOKEN:-}" ) ]]; then
        if ! op vault list </dev/null &>/dev/null; then
            echo "Warning: 1Password env authentication is configured but 'op vault list' failed; check your credentials." >&2
            return 1
        fi
    else
        local account_count
        account_count="$(op account list --format json </dev/null 2>/dev/null | python3 -c 'import json,sys; print(len(json.load(sys.stdin)))' 2>/dev/null || echo 0)"
        if [[ "$account_count" -eq 0 ]]; then
            if [[ ! -t 0 ]]; then
                echo "Note: No 1Password accounts configured (non-interactive shell); run 'mise run ssh' later to install $SSH_KEY_PATH."
                return 0
            fi
            echo "No 1Password accounts configured. Running 'op account add'..."
            op account add
            echo "Signing in to 1Password..."
            eval "$(op signin)"
        elif ! op vault list </dev/null &>/dev/null; then
            if [[ ! -t 0 ]]; then
                echo "Note: 1Password not signed in (non-interactive shell); run 'mise run ssh' later to install $SSH_KEY_PATH."
                return 0
            fi
            echo "Signing in to 1Password..."
            eval "$(op signin)"
        fi
    fi

    local vault_args=()
    [[ -n "$OP_SSH_VAULT" ]] && vault_args+=(--vault "$OP_SSH_VAULT")

    local item_json vault_id item_id
    if ! item_json="$(op item get "$OP_SSH_ITEM" "${vault_args[@]}" --format json 2>/dev/null)"; then
        echo "Warning: 1Password item '$OP_SSH_ITEM' not found. Set OP_SSH_ITEM (and optionally OP_SSH_VAULT) and re-run 'mise run ssh'."
        return 0
    fi

    vault_id="$(printf '%s' "$item_json" | python3 -c 'import json,sys; print(json.load(sys.stdin)["vault"]["id"])')"
    item_id="$(printf '%s' "$item_json" | python3 -c 'import json,sys; print(json.load(sys.stdin)["id"])')"

    mkdir -p "$SSH_DIR"
    chmod 700 "$SSH_DIR"

    TMP_PRIV="$(mktemp "$SSH_DIR/.priv.XXXXXX")"
    TMP_PUB="$(mktemp "$SSH_DIR/.pub.XXXXXX")"

    echo "Fetching SSH keypair from 1Password item '$OP_SSH_ITEM'..."
    op read "op://${vault_id}/${item_id}/private key?ssh-format=openssh" > "$TMP_PRIV"
    op read "op://${vault_id}/${item_id}/public key" > "$TMP_PUB"

    if [[ ! -s "$TMP_PRIV" || ! -s "$TMP_PUB" ]]; then
        echo "Error: Retrieved empty SSH key material from 1Password item '$OP_SSH_ITEM'." >&2
        return 1
    fi

    if [[ -f "$SSH_KEY_PATH" && -f "${SSH_KEY_PATH}.pub" ]] \
        && cmp -s "$TMP_PRIV" "$SSH_KEY_PATH" \
        && cmp -s "$TMP_PUB" "${SSH_KEY_PATH}.pub"; then
        backup_existing_keypairs 1
        chmod 600 "$SSH_KEY_PATH"
        chmod 644 "${SSH_KEY_PATH}.pub"
        rm -f "$TMP_PRIV" "$TMP_PUB"
        TMP_PRIV=""
        TMP_PUB=""
        echo "SSH keypair at $SSH_KEY_PATH{,.pub} is already up to date."
    else
        backup_existing_keypairs 0
        mkdir -p "$(dirname "$SSH_KEY_PATH")"
        chmod 600 "$TMP_PRIV"
        chmod 644 "$TMP_PUB"
        mv "$TMP_PRIV" "$SSH_KEY_PATH"
        mv "$TMP_PUB" "${SSH_KEY_PATH}.pub"
        TMP_PRIV=""
        TMP_PUB=""
        echo "Installed SSH keypair to $SSH_KEY_PATH{,.pub}"
    fi
    KEY_INSTALLED=1
}

authorize_ssh_key() {
    local pub_file="${SSH_KEY_PATH}.pub"
    [[ -s "$pub_file" ]] || return 0

    local pub_line key_body
    pub_line="$(tr -d '\r' < "$pub_file" | awk 'NF {print; exit}')"
    key_body="$(printf '%s\n' "$pub_line" | awk 'NF >= 2 {print $1 " " $2; exit}')"
    [[ -n "$key_body" ]] || return 0

    mkdir -p "$SSH_DIR"
    chmod 700 "$SSH_DIR"

    local auth_keys="$SSH_DIR/authorized_keys"
    if [[ -f "$auth_keys" ]] && grep -qF -- "$key_body" "$auth_keys"; then
        chmod 600 "$auth_keys"
        return 0
    fi

    (
        umask 077
        if [[ -s "$auth_keys" ]] && [[ "$(tail -c 1 "$auth_keys" | wc -l)" -eq 0 ]]; then
            printf '\n' >> "$auth_keys"
        fi
        printf '%s\n' "$pub_line" >> "$auth_keys"
    )
    chmod 600 "$auth_keys"
    echo "Authorized public key from $pub_file in $auth_keys"
}

add_to_ssh_agent() {
    [[ -f "$SSH_KEY_PATH" ]] || return 0
    command -v ssh-add &>/dev/null || return 0

    local agent_rc=0
    ssh-add -l &>/dev/null || agent_rc=$?
    [[ $agent_rc -eq 2 ]] && return 0

    # Skip if this key's fingerprint is already loaded in ssh-agent
    if [[ -f "${SSH_KEY_PATH}.pub" ]] && command -v ssh-keygen &>/dev/null; then
        local fp
        fp="$(ssh-keygen -lf "${SSH_KEY_PATH}.pub" | awk '{print $2}')"
        if [[ -n "$fp" ]] && ssh-add -l 2>/dev/null | grep -qF "$fp"; then
            return 0
        fi
    fi

    echo "Adding $SSH_KEY_PATH to ssh-agent..."
    if [[ "$(uname -s)" == "Darwin" ]]; then
        ssh-add --apple-use-keychain "$SSH_KEY_PATH" 2>/dev/null || ssh-add "$SSH_KEY_PATH"
    else
        ssh-add "$SSH_KEY_PATH"
    fi
}

if confirm_ssh_install; then
    fetch_from_1password
    if [[ "$KEY_INSTALLED" == "1" ]]; then
        authorize_ssh_key
        add_to_ssh_agent
    fi
fi
