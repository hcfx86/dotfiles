# Dotfiles

Cross-platform dotfiles (Debian Trixie and macOS), managed with
[GNU Stow](https://www.gnu.org/software/stow/).

## Directory Structure

```text
dotfiles/
├── ai/            # Shared Kiro + Claude Code rules (stow with --no-folding)
├── curl/          # curl configuration
├── fontconfig/    # Fontconfig aliases (monospace -> JetBrains Mono Nerd Font)
├── git/           # Git configuration
├── nvim/          # Neovim configuration
├── scripts/       # Utility scripts
├── tmux/          # tmux configuration
├── vim-root/      # Plain-Vim config for the root user (Linux only)
├── wezterm/       # WezTerm terminal emulator config
└── zsh/           # ZSH shell configuration
```

## Theming

Rose Pine (the standard **Main** variant) is used throughout: wezterm, tmux and
nvim.

## Dependencies

### Fonts

- [Jetbrains Mono Nerd Font](https://www.nerdfonts.com/font-downloads)

### Core Tools

- **Terminal**: [WezTerm](https://wezterm.org/)
- **Shell**: [ZSH](https://www.zsh.org/)
  - [zsh-syntax-highlighting](https://github.com/zsh-users/zsh-syntax-highlighting)
  - [zsh-autosuggestions](https://github.com/zsh-users/zsh-autosuggestions)
      (submodule)
  - [zsh-completions](https://github.com/zsh-users/zsh-completions)
      (submodule)
- **Package Manager**: [Homebrew/Linuxbrew](https://brew.sh/)
- **Dotfile Management**: [GNU Stow](https://www.gnu.org/software/stow/)
- vim (Debian only) — the system package, used by `vim-root/.vimrc` for a
  plugin-free root editing experience; not installed via Homebrew since
  root won't reliably have Homebrew on `PATH`

### Development Tools

- [Rust](https://www.rust-lang.org/) toolchain (including rust-analyzer and
  rust-gdb)
- [cargo-update](https://github.com/nabijaczleweli/cargo-update) — upgrades
  binaries installed via `cargo install`, via `cargo install-update -a`
- [cargo-deny](https://github.com/EmbarkStudios/cargo-deny) — lints Cargo
  dependency graphs for license/security/duplicate issues
- [Go](https://go.dev/)
- [Neovim](https://neovim.io/)
- [tmux](https://github.com/tmux/tmux) +
  [tmux-plugin-manager](https://github.com/tmux-plugins/tpm)
- [Terraform](https://www.terraform.io/)
- gdb
- delve (`dlv`) — Go debugger, used by nvim-dap
- git-lfs — required by `git/.gitconfig`'s `[filter "lfs"]`
- [Claude Code](https://claude.com/claude-code) CLI, plus the
  `@agentclientprotocol/claude-agent-acp` bridge used by agentic.nvim

### Language Servers & Linters

- Lua: lua-language-server, stylua, luacheck
- JavaScript/TypeScript: prettier, prettier-plugin-go-template
- JSON: prettierd, prettier
- Shell: shfmt, shellcheck, bash-language-server
- Terraform: terraform-ls, tflint
- YAML: yamlfmt
- Python: ruff
- Go: gopls, gofumpt, goimports, golangci-lint (v2) — the last three are not in
  the brew list below; install with
  `go install mvdan.cc/gofumpt@v0.12.0`,
  `go install golang.org/x/tools/cmd/goimports@v0.52.0` and
  `go install github.com/golangci/golangci-lint/v2/cmd/golangci-lint@v2.15.0`.
  golangci-lint must be built with a Go at least as new as the toolchain: v1.x
  fails on Go 1.27 with "export data version 5 is greater than maximum
  supported version 2". v2 rejects a v1 `.golangci.yml`; `golangci-lint
  migrate` converts one
- Markdown: markdownlint-cli2

### Extras

- pipx
- awscli (v2), bash 5+ and jq — used by `scripts/infra/aws-assume`, which
  backs the `awsume` shell function (replaces the deprecated awsume tool)
- podman — on macOS, `scripts/infra/podman-machine-setup` creates or repairs the
  rootful machine used for local k3d clusters
- wl-clipboard (Debian only)
- secret-tool (Debian only)
- xclip (Debian only) — X11 clipboard fallback in `totp -c` when not
  running under Wayland
- keepassxc (`keepassxc-cli`) — the `kpget`/`kptotp`/`totp` helpers in
  `zsh/.zsh_aliases`
- fzf
- ripgrep (`rg`) — used by fzf-lua's live grep
- fd — used by fzf-lua's file picker
- notify-send (`libnotify-bin`, Debian only) — desktop notifications from
  `nvim/.config/nvim/lua/plugins/ai.lua` when the agent needs approval or
  finishes while Neovim is unfocused; skipped silently if absent
- tree
- tree-sitter-cli
- lesspipe
- cbonsai

## Installation

### Prerequisites

1. **Install Rust**

```bash
curl --proto '=https' --tlsv1.2 -sSf https://sh.rustup.rs | sh
rustup component add rust-analyzer
cargo install cargo-update cargo-deny
```

1. **Install Homebrew**

```bash
/bin/bash -c "$(curl -fsSL https://raw.githubusercontent.com/Homebrew/install/HEAD/install.sh)"
```

1. **Install the Claude ACP bridge**

agentic.nvim talks to Claude over ACP and does not manage the binary itself.
Install it globally, then authenticate once with the Claude Code CLI — no API
key is needed:

```bash
npm i -g @agentclientprotocol/claude-agent-acp
claude /login
```

1. **Install tmux-plugin-manager**

```bash
mkdir -p ~/.tmux/plugins
git clone https://github.com/tmux-plugins/tpm ~/.tmux/plugins/tpm
```

### Platform-Specific Setup

#### Debian Trixie

1. **Install Terraform**

```bash
wget -O - https://apt.releases.hashicorp.com/gpg | sudo gpg --dearmor -o /usr/share/keyrings/hashicorp-archive-keyring.gpg
echo "deb [arch=$(dpkg --print-architecture) signed-by=/usr/share/keyrings/hashicorp-archive-keyring.gpg] https://apt.releases.hashicorp.com bookworm main" | sudo tee /etc/apt/sources.list.d/hashicorp.list
sudo apt update && sudo apt install terraform
```

1. **Install Dependencies**

```bash
# WezTerm isn't in the default apt repos — install it from https://wezterm.org/installation.html
# System packages
sudo apt install zsh tmux stow zsh-syntax-highlighting less cbonsai shfmt shellcheck lua-check libsecret-tools wl-clipboard xclip podman qemu-system-x86 qemu-utils virtiofsd gvproxy gdb git-lfs tree vim libnotify-bin keepassxc jq

# Homebrew packages
brew install neovim stylua lua-language-server bash-language-server prettier prettierd yamlfmt terraform-ls tflint ruff markdownlint-cli2 fzf ripgrep fd tree-sitter-cli

# Node packages
npm install --save-dev prettier prettier-plugin-go-template

# Prevent Python conflicts
brew unlink python3
```

#### macOS

```bash
# Core tools
brew install curl git zsh tmux stow zsh-syntax-highlighting lesspipe cbonsai tree git-lfs
brew install --cask wezterm

# Development tools
brew install neovim stylua lua-language-server bash-language-server prettier prettierd yamlfmt terraform-ls tflint ruff fzf ripgrep fd tree-sitter-cli podman gdb
# AWS SSM Session Manager plugin (needed by `aws ssm start-session`); keep it brew-managed, don't use the AWS bundled installer
brew install --cask session-manager-plugin

# Node packages
npm install --save-dev prettier prettier-plugin-go-template
```

### Setup

1. **Clone this repository**:

```bash
git clone --recurse-submodules https://github.com/yourusername/dotfiles.git ~/dotfiles
cd ~/dotfiles
```

1. **Deploy configurations using Stow**:

```bash
stow zsh tmux git nvim curl wezterm

# Linux only
stow fontconfig
```

1. Change the default shell

```bash
chsh -s /bin/zsh
```

1. **Set up tmux plugins**:

    - Start a tmux session
    - Press `C-b I` to install plugins

2. **Git configuration**:
    - Create a `~/.gitconfig.local` file with personal config
    - See `~/.gitconfig.local.example` for reference

3. **Root vimrc (Linux only)**: gives the root user a similar plain-Vim
   editing experience for `sudo vim`/`su -`, without installing Neovim, a
   plugin manager, or any plugin onto that account. `-d` points stow at this
   clone (owned by your regular user) while `-t` overrides the target to
   `/root`:

    ```bash
    sudo stow -d ~/dotfiles -t /root vim-root
    ```

    Requires the system `vim` package (see Dependencies); this is unrelated
    to Neovim and doesn't need `nvim/` stowed at all.

## Updating

To update the dotfiles repository and all submodules:

```bash
cd ~/dotfiles
git pull
git submodule update --init --recursive
```
