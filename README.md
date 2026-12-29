# Dotfiles (mise)

Minimalist, cross-platform (macOS + Debian/Ubuntu/Linux Mint + Fedora) dotfile and toolchain setup managed entirely with **[mise](https://mise.jdx.dev)**, built around **Ghostty**, **Herdr TUI**, **Zsh**, and **Neovim 0.12+**, with Vi editing mode enabled everywhere.

> Interactive field guide: open [docs/guide.html](docs/guide.html) in your browser (`open docs/guide.html`).

## Stack

- **Manager & Toolchains:** [mise](https://mise.jdx.dev)
  - Native dotfiles (`[dotfiles]` in `mise.toml`): `mise dot apply`, `mise dot diff`, `mise dot status` (uses `symlink-each`, OS-scoped entries, and a managed `~/.profile` block)
  - Repo tasks (`mise.toml`): `apply`, `packages`, `tools`
  - Global tools (`~/.config/mise/config.toml`): Go, Python, Ruby, Node, Rust, Neovim, `tree-sitter`, `ripgrep`, `fd`, `fzf`, `direnv`, `zoxide`, `sheldon`, `starship`, `atuin`, `gh`, `jq`, `btop`, and 10 LSP servers (`gopls`, `pyright`, `ruby-lsp`, `bash-language-server`, `terraform-ls`, `lua-language-server`, `rust-analyzer`, `typescript-language-server`, `vscode-langservers-extracted`, `yaml-language-server`)
  - Shims (`~/.local/share/mise/shims`) exposed to interactive shells, non-interactive shells, login shells, systemd user sessions, Neovim, and coding agents
- **Terminal (Desktop/GUI):** [Ghostty](https://ghostty.org) (`Iosevka Nerd Font`, size 16, `ssh-env` / `ssh-terminfo`)
- **Multiplexer:** [Herdr TUI](https://herdr.dev) (`Ctrl-j` prefix, Catppuccin theme, native agent state & Kitty graphics passthrough)
- **Shell:** Zsh (set as default login shell, Vi mode, 24h `compinit` cache, runtime OS detection)
  - Plugin manager: [Sheldon](https://sheldon.cli.rs) (`zsh-completions`, `fzf-tab`, `fast-syntax-highlighting`, `zsh-autosuggestions`)
  - Prompt: [Starship](https://starship.rs) (with Vi normal/insert mode indicator)
  - History: [Atuin](https://atuin.sh) (`keymap_mode = "auto"`)
- **Readline:** `~/.inputrc` (`editing-mode vi` for bash, python, sqlite3, etc.)
- **Editor:** Neovim 0.12+ native-first (`vim.pack`, built-in `catppuccin` Mocha, native statusline/progress/completion/LSP/indent guides, `telescope`, `nvim-treesitter`, `nvim-lspconfig`, `gitsigns`, `nvim-surround`, `nvim-dap`)
- **Containers:** Podman (rootless on Linux, `podman machine` on macOS) with `docker` CLI shim (`podman-docker` on Linux, `~/.local/bin/docker` on macOS) and Docker Compose v2 (`~/.local/bin/docker-compose`), installed only when no container runtime is already present
- **Agents:** [Pi coding agent](https://pi.dev) (see [docs/pi.md](docs/pi.md)), [Antigravity CLI](https://antigravity.google) (`agy`)

## Repository Layout

```text
.
├── mise.toml                 # Native [dotfiles] entries + bootstrap tasks (apply, packages, tools)
├── bootstrap.sh              # Zero-prerequisite bootstrap (installs mise, runs `mise run apply`)
├── scripts/
│   ├── packages.sh           # Minimal OS packages (incl. Podman & Linux mDNS/Avahi) + Ghostty & Nerd Font (non-headless)
│   └── tools.sh              # Runs `mise install -y`, installs herdr/pi/agy, syncs sheldon, sets zsh
├── docs/
└── home/
    ├── .zshenv
    ├── .zshrc
    ├── .inputrc
    ├── .config/
    │   ├── environment.d/mise.conf
    │   ├── mise/config.toml
    │   ├── sheldon/plugins.toml
    │   ├── starship.toml
    │   ├── atuin/config.toml
    │   ├── herdr/config.toml
    │   ├── nvim/init.lua
    │   ├── git/config
    │   ├── git/ignore
    │   ├── gh/config.yml
    │   ├── containers/containers.conf
    │   └── ghostty/config
    └── .pi/agent/settings.json
```

## Quick Start

From a cloned repo on a fresh machine:

```bash
./bootstrap.sh
```

Or once `mise` is installed:

```bash
mise trust
mise run apply    # full bootstrap/sync (packages -> mise dot apply -> tools)
mise dot apply    # deploy/update dotfiles only
mise dot diff     # preview dotfile changes
mise dot status   # check dotfile state
mise upgrade      # upgrade all runtimes, CLI tools, and LSPs
```

## Headless Linux

`scripts/packages.sh` automatically detects headless Linux when neither `DISPLAY` nor `WAYLAND_DISPLAY` is set (or when `DOTFILES_HEADLESS=1`) and skips Ghostty and Nerd Font.

## Local Overrides

Machine-specific or private settings (not committed) can live in:

- `~/.zshrc.local`
- `~/.config/zsh/private-config.zsh`
- `~/.gitconfig` (machine-local Git overrides; takes precedence over `~/.config/git/config`)
