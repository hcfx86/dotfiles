# Dotfiles

Cross-platform dotfiles (Debian Trixie and macOS), managed with
[GNU Stow](https://www.gnu.org/software/stow/).

## Directory Structure

```
dotfiles/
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
├── swaync/        # Sway Notification Center config (Sway/Debian only)
├── swayr/         # swayr LRU window switcher config (Sway/Debian only)
├── telegram/      # Telegram Desktop autostart entry
├── tmux/          # tmux configuration
├── vim-root/      # Plain-Vim config for the root user (Linux only)
├── waybar/        # waybar status bar config (Sway/Debian only)
├── wallpaper/     # Desktop wallpapers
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

The wallpaper is `wallpaper/.wallpapers/building.jpg`. sway shows a 1920x1280
downscale of it (`building-1920.jpg`) immediately after login and swaps in the
full-size original a few seconds later - see `sway/.config/sway/scripts/wallpaper.sh`.
The downscale is regenerated with:

```bash
magick wallpaper/.wallpapers/building.jpg -resize 1920x1280 -quality 90 -strip wallpaper/.wallpapers/building-1920.jpg
```

gtklock's background is a full-resolution blurred copy of the original
(`building-blur.jpg`, referenced from `gtklock/.config/gtklock/style.css` -
GTK3 CSS can't blur, so it's baked into the image):

```bash
magick wallpaper/.wallpapers/building.jpg -blur 0x50 -quality 85 -strip wallpaper/.wallpapers/building-blur.jpg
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

- [Sway](https://swaywm.org/) + swayidle + swaybg (wallpaper, via `wallpaper.sh`)
- [gtklock](https://github.com/jovanlanik/gtklock) — screen locker (`ext-session-lock`, styled by `gtklock/.config/gtklock/style.css`)
- [SDDM](https://github.com/sddm/sddm) + kwin-wayland — Wayland-native display
  manager; kwin (`kwin_wayland`, no Plasma session) hosts the greeter so no X
  server is needed. `swaybg` (installed with sway) draws the wallpaper behind
  the greeter, and kwin is kept alive after the greeter closes so that
  wallpaper stays on screen while SDDM sets up the session.
  `SessionCommand` is `sway/.config/sway/scripts/sddm-session.sh`: it tells
  kwin to exit (via `/tmp/sddm-handoff`), waits for it to release the GPU
  before sway starts, and puts `~/.cargo/bin` on `PATH` (`.zshenv` only does
  that for interactive shells, and swayrd lives there)
- [waybar](https://github.com/Alexays/Waybar)
- [sway-notification-center](https://github.com/ErikReider/SwayNotificationCenter)
  (`swaync`) — notification daemon + panel, shown as a waybar module
- [wofi](https://hg.sr.ht/~scoopta/wofi) — app launcher and the menus used by
  `sway/.config/sway/scripts/*.sh` (Wi-Fi, audio input/output, power, window
  switcher)
- [foot](https://codeberg.org/dnkl/foot) terminal
- mate-polkit — polkit authentication agent
- grim — screenshots (`Print` key)
- network-manager (`nmcli`) — Wi-Fi menu (`wifi-menu.sh`)
- wireplumber (`wpctl`) — audio input/output menus (`audio-menu.sh`) and the
  swaync mic slider
- bluez (`bluetoothctl`) — Bluetooth toggle in the swaync buttons-grid
- blueman — Bluetooth manager GUI, opened from the waybar bluetooth module
- ImageMagick (`magick`) — only to regenerate the derived wallpapers (see
  Theming): the downscaled `building-1920.jpg`, whose ~40 ms decode versus
  ~220 ms for the original shortens the blank gap after login, and the
  blurred `building-blur.jpg` used by gtklock
- keepassxc — password manager, autostarted (via `start-keepassxc.sh`, which
  keeps focus on workspace 1) and pinned to workspace 9
- jq — used by `reload-keep-layout.sh`, `sway-layout.sh`,
  `swaync-toggle.sh`, `window-switcher.sh`, `reset-workspaces.sh` and
  `start-keepassxc.sh`
- [swayr](https://git.sr.ht/~tsdh/swayr) + swayrd — LRU window switcher and
  workspace re-layout ($mod+Tab/$mod+Shift+Tab, $mod+w/$mod+e); `swayrd` is
  started by `sway/.config/sway/config` and also handles automatic
  split-direction switching (`swayr/.config/swayr/config.toml`'s
  `[layout] auto_tile`), replacing the standalone autotiling package.
  Installed via `cargo install swayr` (see Development Tools for
  cargo-update/cargo-deny)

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
- Go: gopls, golangci-lint (v1.64), gofumpt
- Markdown: markdownlint-cli2

### Extras

- pipx
- awsume
- terragrunt
- podman
- wl-clipboard (Debian only)
- secret-tool (Debian only)
- xclip (Debian only) — X11 clipboard fallback in `totp -c` when not
  running under Wayland
- flatpak + the Telegram Desktop flatpak (`org.telegram.desktop`, Debian
  only) — see `telegram/.config/autostart/org.telegram.desktop.desktop`
- fzf
- ripgrep (`rg`) — used by fzf-lua's live grep
- fd — used by fzf-lua's file picker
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
sudo apt install zsh tmux stow zsh-syntax-highlighting less cbonsai shfmt shellcheck lua-check libsecret-tools wl-clipboard xclip podman qemu-system-x86 qemu-utils virtiofsd gvproxy gdb git-lfs tree flatpak vim

# Sway window manager and related tools
sudo apt install sway swayidle gtklock sddm kwin-wayland imagemagick qml6-module-qt5compat-graphicaleffects waybar sway-notification-center wofi foot mate-polkit grim network-manager wireplumber bluez blueman keepassxc jq fonts-roboto-unhinted fonts-font-awesome

# swayr (LRU window switcher, auto-tiling, workspace re-layout) - not packaged for apt, install via cargo
# (requires cargo-update/cargo-deny from the Prerequisites step above)
cargo install swayr

# Homebrew packages
brew install neovim stylua lua-language-server bash-language-server prettier prettierd yamlfmt terraform-ls tflint ruff markdownlint-cli2 fzf ripgrep fd terragrunt tree-sitter-cli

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
brew install neovim stylua lua-language-server bash-language-server prettier prettierd yamlfmt terraform-ls tflint ruff fzf ripgrep fd terragrunt tree-sitter-cli podman gdb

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
stow zsh tmux git nvim curl wezterm wallpaper

# Debian/Sway only
stow sway waybar swaync swayr wofi foot fontconfig rose-pine-moon gtklock

# Optional: autostart Telegram Desktop (requires the flatpak installed first)
flatpak install flathub org.telegram.desktop
stow telegram
```

1. **Display manager (Debian/Sway only)**: `-t /` so the package's `etc/`
   lands in the system `/etc`; then swap greetd for SDDM (the sway package already ships
   the `sway.desktop` Wayland session SDDM lists):

```bash
sudo stow -d ~/dotfiles -t / sddm
sudo systemctl disable greetd
sudo systemctl enable sddm   # takes effect on next boot
```

    The greeter theme,
    [sddm-rose-pine](https://github.com/lwndhrst/sddm-rose-pine), isn't packaged for apt and was installed by hand. The stowed
    `10-wayland.conf` already selects it under `[Theme]`, so it only needs
    to be present in SDDM's theme directory:

    ```bash
    git clone https://github.com/lwndhrst/sddm-rose-pine.git
    sudo mv sddm-rose-pine /usr/share/sddm/themes
    ```

    Debian's SDDM is Qt6-only, but the theme is written for Qt5. Without
    `QtVersion=6` SDDM looks for the missing `/usr/bin/sddm-greeter` and
    silently falls back to the default theme; `QtGraphicalEffects` no longer
    exists in Qt6; and Qt6 passes empty `theme.conf` values (`FontSize=`,
    `HeaderText=`) to QML as `undefined` instead of `""`, so the theme's
    `!== ""` checks zero out the font size and collapse the login form
    layout. Qt6's per-state palettes also leave the disabled user-icon
    button with an opaque black background, and the hidden user `ComboBox`
    leaks the first letter of the username next to the icon; and the default
    placeholder text colour is unreadable on the dark fields. Patch the theme
    after moving it (needs `qml6-module-qt5compat-graphicaleffects`):

    ```bash
    cd /usr/share/sddm/themes/sddm-rose-pine
    sudo sed -i 's/^import QtGraphicalEffects 1.0$/import Qt5Compat.GraphicalEffects/' Main.qml Components/*.qml
    sudo sed -i '/^MainScript=/i QtVersion=6' metadata.desktop
    sudo sed -i 's/config\.FontSize !== ""/config.FontSize/' Main.qml
    sudo sed -i 's/config\.HeaderText !==""/config.HeaderText/' Components/Clock.qml
    sudo sed -i 's|^\( *\)icon.source: Qt.resolvedUrl("../Assets/User.svgz")$|&\n\1background: Item { }|' Components/Input.qml
    sudo sed -i 's|^\( *\)textRole: "name"$|&\n\1contentItem: Item { }|' Components/Input.qml
    sudo sed -i 's#^\( *\)placeholderText: config\.Translate\(Username\|Password\)Placeholder.*$#&\n\1placeholderTextColor: root.palette.text#' Components/Input.qml
    ```

    The greeter runs as the `sddm` user and can't read `$HOME`, so the
    wallpaper is copied into the theme directory and selected through the
    theme's `theme.conf.user` override, which leaves the upstream
    `theme.conf` untouched. Repeat the copy whenever the wallpaper changes
    (and update the image path in `CompositorCommand` in `10-wayland.conf`,
    which draws it behind the greeter):

    ```bash
    cd /usr/share/sddm/themes/sddm-rose-pine
    sudo cp ~/.wallpapers/building.jpg .
    printf '[General]\nBackground="building.jpg"\n' | sudo tee theme.conf.user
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
