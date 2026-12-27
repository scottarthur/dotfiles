#!/usr/bin/env bash
set -euo pipefail

export PATH="$HOME/.local/share/mise/shims:$HOME/.local/bin:$PATH"

SSH_DIR="$HOME/.ssh"
SSH_KEY_PATH="${SSH_KEY_PATH:-$SSH_DIR/id_ed25519}"
OP_SSH_ITEM="${OP_SSH_ITEM:-Homelab}"
OP_SSH_VAULT="${OP_SSH_VAULT:-Private}"

fetch_from_1password() {
    if [[ -f "$SSH_KEY_PATH" && -f "${SSH_KEY_PATH}.pub" ]]; then
        return 0
    fi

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

    local tmp_priv tmp_pub
    tmp_priv="$(mktemp "$SSH_DIR/.priv.XXXXXX")"
    tmp_pub="$(mktemp "$SSH_DIR/.pub.XXXXXX")"
    trap 'rm -f "$tmp_priv" "$tmp_pub"' RETURN

    echo "Fetching SSH keypair from 1Password item '$OP_SSH_ITEM'..."
    op read "op://${vault_id}/${item_id}/private key?ssh-format=openssh" > "$tmp_priv"
    op read "op://${vault_id}/${item_id}/public key" > "$tmp_pub"

    if [[ ! -s "$tmp_priv" || ! -s "$tmp_pub" ]]; then
        echo "Error: Retrieved empty SSH key material from 1Password item '$OP_SSH_ITEM'." >&2
        return 1
    fi

    chmod 600 "$tmp_priv"
    chmod 644 "$tmp_pub"
    mv "$tmp_priv" "$SSH_KEY_PATH"
    mv "$tmp_pub" "${SSH_KEY_PATH}.pub"
    echo "Installed SSH keypair to $SSH_KEY_PATH{,.pub}"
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
    if [[ $agent_rc -eq 2 ]]; then
        echo "Note: No ssh-agent running in this environment. Start one and run: ssh-add $SSH_KEY_PATH"
        return 0
    fi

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

fetch_from_1password
authorize_ssh_key
add_to_ssh_agent
