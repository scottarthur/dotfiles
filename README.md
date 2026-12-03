# Dotfiles (Chezmoi)

Minimalist, cross-platform (macOS + Debian/Ubuntu/Linux Mint + Fedora) dotfile baseline managed with **[chezmoi](https://www.chezmoi.io)**, built around **Ghostty**, **Herdr TUI**, **Zsh**, and **Neovim**, with Vi editing mode enabled everywhere.

> Interactive field guide: open [docs/guide.html](docs/guide.html) in your browser (`open docs/guide.html`).

## Stack

- **Terminal (Desktop/GUI):** [Ghostty](https://ghostty.org) (`Iosevka Nerd Font`, size 16, `ssh-env` / `ssh-terminfo`)
- **Multiplexer:** [Herdr TUI](https://herdr.dev) (`Ctrl-j` prefix, Catppuccin theme, native agent state & Kitty graphics passthrough)
- **Shell:** Zsh (set as default login shell, sub-20ms startup, Vi mode, 24h `compinit` cache, OS paths rendered at apply time)
  - Plugin manager: [Sheldon](https://sheldon.cli.rs) (`zsh-completions`, `fzf-tab`, `fast-syntax-highlighting`, `zsh-autosuggestions`)
  - Prompt: [Starship](https://starship.rs) (with Vi normal/insert mode indicator)
  - History: [Atuin](https://atuin.sh) (`keymap_mode = "auto"`)
  - Runtimes: [mise](https://mise.jdx.dev) (`~/.config/mise/config.toml` managing latest Go, Python, Node, and Rust)
  - Navigation & Env: [Zoxide](https://github.com/ajeetdsouza/zoxide), [direnv](https://direnv.net), `fzf`, `fd`, `ripgrep`
- **Readline:** `~/.inputrc` (`editing-mode vi` for bash, python, sqlite3, etc.)
- **Editor:** Neovim (latest release on Debian/Ubuntu; `lazy.nvim`, Catppuccin Mocha, `nvim-tree`, `telescope`, `treesitter`, `mason` + `nvim-lspconfig`, `nvim-cmp`, `gitsigns`, `nvim-dap`)
- **CLI & Agents:** GitHub CLI (`gh`), [Pi coding agent](https://pi.dev) (see [docs/pi.md](docs/pi.md)), [Antigravity CLI](https://antigravity.google) (`agy`)

## Repository Layout

`.chezmoiroot` points chezmoi to [home/](home):

```text
.
├── .chezmoiroot                                   # Sets chezmoi source root to home/
├── bootstrap.sh                                   # Optional: installs chezmoi if missing, then init --apply
├── docs/pi.md                                     # Pi documentation
└── home/
    ├── .chezmoi.toml.tmpl                         # Detects osid (darwin / linux-debian / linux-fedora) & headless
    ├── .chezmoiignore                             # Skips .config/ghostty/** on headless hosts
    ├── .chezmoidata/packages.yaml                 # OS-agnostic canonical package list by feature + OS map
    ├── .chezmoiscripts/
    │   ├── run_onchange_before_10-install-packages.sh.tmpl  # Native OS packages (brew / apt / dnf)
    │   └── run_onchange_after_20-setup-tools.sh.tmpl        # Custom installers (mise, Neovim, etc.), sheldon sync, default zsh
    ├── dot_zshenv
    ├── dot_zshrc.tmpl
    ├── dot_inputrc
    ├── dot_config/
    │   ├── mise/config.toml
    │   ├── sheldon/plugins.toml
    │   ├── starship.toml
    │   ├── atuin/config.toml
    │   ├── herdr/config.toml
    │   ├── nvim/init.lua
    │   ├── gh/config.yml
    │   └── ghostty/config
    └── dot_pi/agent/settings.json
```

## Quick Start

From a cloned repo (installs `chezmoi` if needed, then runs `chezmoi init --source . --apply`):

```bash
./bootstrap.sh
```

Or directly with `chezmoi`:

```bash
chezmoi init --source . --apply
# Preview changes first:
chezmoi diff
```

Once pushed to GitHub:

```bash
chezmoi init --apply <your-github-username>
```

## Headless Linux

`home/.chezmoi.toml.tmpl` sets `headless = false` automatically on macOS or Linux sessions with `DISPLAY` / `WAYLAND_DISPLAY`. When running `chezmoi init` on Linux without a display server, it prompts once (or defaults to `true` non-interactively) and skips Ghostty, Nerd Font, and `~/.config/ghostty/config`.

## Local Overrides

Machine-specific or private settings (not committed) can live in:

- `~/.zshrc.local`
- `~/.config/zsh/private-config.zsh`
