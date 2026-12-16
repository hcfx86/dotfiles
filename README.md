# Dotfiles

Cross-platform dotfiles (Debian Trixie and macOS), managed with
[GNU Stow](https://www.gnu.org/software/stow/).

## Directory Structure

```text
dotfiles/
├── ai/            # Shared Kiro + Claude Code rules (stow with --no-folding)
├── curl/          # curl configuration
├── fontconfig/    # Fontconfig aliases (monospace -> JetBrains Mono Nerd Font)
├── foot/          # foot terminal emulator config (Sway/Debian only)
├── git/           # Git configuration
├── gtklock/       # gtklock screen locker theme (Sway/Debian only)
├── nvim/          # Neovim configuration
├── rose-pine-moon/ # Shared color palette for waybar/swaync CSS (Sway/Debian only)
├── scripts/       # Utility scripts
├── sddm/          # SDDM Wayland greeter config, stowed into /etc (Debian only)
├── sway/          # Sway window manager config (Debian only)
├── system/        # Greeter compositor config + the sway snippets it shares
│                  #   with the session; installed into /etc, NOT stowed
├── swaync/        # Sway Notification Center config (Sway/Debian only)
├── swayr/         # swayr LRU window switcher config (Sway/Debian only)
├── telegram/      # Telegram Desktop autostart entry
├── tmux/          # tmux configuration
├── vim-root/      # Plain-Vim config for the root user (Linux only)
├── waybar/        # waybar status bar config (Sway/Debian only)
├── wallpaper/     # Wallpaper masters; installed into /usr/local, NOT stowed
├── wezterm/       # WezTerm terminal emulator config
├── wofi/          # wofi launcher/menu config (Sway/Debian only)
└── zsh/           # ZSH shell configuration
```

## Theming

Rose Pine is used throughout, but not in a single variant: sway, waybar,
swaync and wofi (window-manager chrome) use the **Moon** variant via
`rose-pine-moon/.config/rose-pine-moon.css`; wezterm, foot, tmux and nvim
(terminal/editor) intentionally use the standard **Main** variant instead.
This is a deliberate split, not an inconsistency to fix.

`wallpaper/building.jpg` is the git master, installed to
`/usr/local/share/backgrounds/` rather than stowed into `$HOME`: the SDDM
greeter runs as the `sddm` user and can't read a `0700` home. That one file
backs the session and the greeter; the greeter theme bundles a copy as its default — see
[`system/README.md`](system/README.md#the-wallpaper).

gtklock's background is a full-resolution blurred copy of the original
(`building-blur.jpg`, referenced from `gtklock/.config/gtklock/style.css` -
GTK3 CSS can't blur, so it's baked into the image):

```bash
magick wallpaper/building.jpg -blur 0x50 -quality 85 -strip wallpaper/building-blur.jpg
```

## Dependencies

### Fonts

- [Jetbrains Mono Nerd Font](https://www.nerdfonts.com/font-downloads)
- Roboto (Debian: `fonts-roboto-unhinted`) — UI font for sway, waybar and wofi
- Font Awesome (Debian: `fonts-font-awesome`) — waybar module icons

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

### Window Manager (Debian only)

- [Sway](https://swaywm.org/) + swayidle + swaybg. `output * bg` is not drawn
  by sway itself: sway spawns the separate `swaybg` binary (installed with
  sway) to do it
- [gtklock](https://github.com/jovanlanik/gtklock) — screen locker (`ext-session-lock`, styled by `gtklock/.config/gtklock/style.css`)
- [SDDM](https://github.com/sddm/sddm) — Wayland-native display manager; no X
  server is needed. A second sway instance hosts the greeter
  (`CompositorCommand`), configured by `system/sway-greeter.conf`, which also
  gives the login screen the same tap-to-click and keyboard layout as the
  session. The screen still goes black between the two compositors for ~470ms,
  measured from the journal: only one process at a time can be DRM master, so
  nothing can paint across the handover. Roughly a third of that is SDDM's own
  greeter teardown, a third is sway starting, and a third is `swaybg` decoding
  the wallpaper. `SessionCommand` is
  `sway/.config/sway/scripts/sddm-session.sh`: it waits for the greeter's
  compositor to release the GPU before the session's sway starts, and puts
  `~/.cargo/bin` on `PATH` (`.zshenv` only does that for interactive shells,
  and swayrd lives there)
- [waybar](https://github.com/Alexays/Waybar)
- [sway-notification-center](https://github.com/ErikReider/SwayNotificationCenter)
  (`swaync`) — notification daemon + panel, shown as a waybar module. Started
  by its packaged D-Bus-activated `swaync.service`, not from the sway config
- [wofi](https://hg.sr.ht/~scoopta/wofi) — app launcher and the menus used by
  `sway/.config/sway/scripts/*.sh` (Wi-Fi, audio input/output, power) and by
  swayr's window picker. Every call site goes through `wofi-launcher.sh`, which
  pins the popup to one output
- [foot](https://codeberg.org/dnkl/foot) terminal
- mate-polkit — polkit authentication agent
- grim,slurp,swappy — screenshots (`Print` key)
- network-manager (`nmcli`) — Wi-Fi menu (`wifi-menu.sh`)
- wireplumber (`wpctl`) — audio input/output menus (`audio-menu.sh`) and the
  swaync mic slider
- bluez (`bluetoothctl`) — Bluetooth toggle in the swaync buttons-grid
- blueman — Bluetooth manager GUI, opened from the waybar bluetooth module
- ImageMagick (`magick`) — only to regenerate the derived wallpaper (see
  Theming): the blurred `building-blur.jpg` used by gtklock
- keepassxc — password manager, autostarted (via `start-keepassxc.sh`, which
  keeps focus on workspace 1) and pinned to workspace 9
- jq — used by `reload-keep-layout.sh`, `swaync-toggle.sh`,
  `reset-workspaces.sh`, `start-keepassxc.sh`, `sway-move-in-workspace.sh`
  and `sway_common.sh`'s shared helpers
- util-linux (`flock`) — `wofi-launcher.sh`'s single-menu lock. Normally
  already present as an essential package
- [swayr](https://git.sr.ht/~tsdh/swayr) + swayrd — the window picker
  ($mod+Tab, also the three-finger swipe-up gesture), workspace re-layout
  (the $mod+Shift+l layout picker and waybar's layout module click) and
  automatic split-direction switching
  (`swayr/.config/swayr/config.toml`'s `[layout] auto_tile`, so no separate
  autotiling package is needed). `swayrd` is started by
  `sway/.config/sway/config`. Installed via `cargo install swayr` (see
  Development Tools for cargo-update/cargo-deny)

### Development Tools

- [Rust](https://www.rust-lang.org/) toolchain (including rust-analyzer and
  rust-gdb)
- [cargo-update](https://github.com/nabijaczleweli/cargo-update) — upgrades
  binaries installed via `cargo install` (e.g. swayr), via
  `cargo install-update -a`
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
- flatpak + the Telegram Desktop flatpak (`org.telegram.desktop`, Debian
  only) — see `telegram/.config/autostart/org.telegram.desktop.desktop`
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
sudo apt install zsh tmux stow zsh-syntax-highlighting less cbonsai shfmt shellcheck lua-check libsecret-tools wl-clipboard xclip podman qemu-system-x86 qemu-utils virtiofsd gvproxy gdb git-lfs tree flatpak vim libnotify-bin

# Sway window manager and related tools
sudo apt install sway swayidle gtklock sddm imagemagick qml6-module-qt5compat-graphicaleffects waybar sway-notification-center wofi foot mate-polkit grim slurp swappy network-manager wireplumber bluez blueman keepassxc jq util-linux fonts-roboto-unhinted fonts-font-awesome

# swayr (LRU window switcher, auto-tiling, workspace re-layout) - not packaged for apt, install via cargo
# (requires cargo-update/cargo-deny from the Prerequisites step above)
cargo install swayr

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

# Debian/Sway only
stow sway waybar swaync swayr wofi foot fontconfig rose-pine-moon gtklock

# Optional: autostart Telegram Desktop (requires the flatpak installed first)
flatpak install flathub org.telegram.desktop
stow telegram
```

1. **Display manager (Debian/Sway only)**: `-t /` so the package's `etc/` lands
   in the system `/etc`; then swap greetd for SDDM (the sway package already
   ships the `sway.desktop` Wayland session SDDM lists):

```bash
sudo stow -d ~/dotfiles -t / sddm
sudo systemctl disable greetd
sudo systemctl enable sddm   # takes effect on next boot
```

   The greeter's compositor config, the sway snippets it shares with the
   session, and the wallpaper are **installed rather than stowed** — the
   greeter runs as the `sddm` user, which can't read a `0700` home. Run the
   `install` commands in [`system/README.md`](system/README.md); the `wallpaper`
   package is deployed from there too, not with `stow`.

   The greeter theme is cloned from its own repo — see
   [`sddm/README.md`](sddm/README.md).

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
