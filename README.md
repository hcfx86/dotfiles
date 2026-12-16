# Dotfiles

Dotfiles for **workstation** (NixOS, stock GNOME) and the work Mac, managed with a
Nix flake and [Home Manager](https://github.com/nix-community/home-manager).

The configs themselves stay plain files (`.zshrc`, `.tmux.conf`, `init.lua`,
...). Home Manager installs the tools they call and symlinks each file into
place, pointing straight at this checkout, so edits apply without a rebuild.
That only works with the repo cloned to **`~/dotfiles`**.

## Directory Structure

```text
dotfiles/
├── flake.nix      # Entry point: workstation's NixOS config + the Mac's Home Manager config
├── hosts/workstation/   # NixOS system config (Framework 13, GNOME, Tailscale, podman)
├── home/          # Home Manager: common.nix (both machines), linux.nix, darwin.nix
├── ai/            # Shared Kiro + Claude Code rules
├── curl/          # curl configuration
├── fontconfig/    # Fontconfig aliases (monospace -> JetBrains Mono Nerd Font, Linux only)
├── ghostty/       # Ghostty terminal config
├── git/           # Git configuration
├── nvim/          # Neovim configuration
├── scripts/       # Utility scripts
├── tmux/          # tmux configuration
├── vim-root/      # Plain-Vim config for the root user (Linux only)
└── zsh/           # ZSH shell configuration
```

Each config directory mirrors where its files land in `$HOME` (e.g.
`nvim/.config/nvim` becomes `~/.config/nvim`); `home/common.nix` and
`home/linux.nix` hold the links.

## Theming

Rose Pine (the standard **Main** variant) is used throughout: Ghostty (its
built-in `Rose Pine` theme), tmux and nvim.

## Dependencies

Everything Nix can install is declared in Nix, with a comment on anything whose
user isn't obvious:

- `home/common.nix` — tools both machines need: shell utilities, Neovim and the
  LSPs/formatters/linters its config calls, Go, Rust (`rustup`), Terraform,
  Claude Code and the ACP bridge agentic.nvim uses, the JetBrains Mono Nerd Font
- `home/linux.nix` / `home/darwin.nix` — platform-only extras
- `hosts/workstation/configuration.nix` — system-wide: GNOME, Tailscale, podman,
  desktop apps, and `vim` + `shfmt` for root

Not managed by Nix:

- **macOS, from Homebrew**: the `ghostty` cask; the `session-manager-plugin`
  cask (needed by `aws ssm start-session`; keep it brew-managed, don't use the
  AWS bundled installer); `podman`, which `scripts/infra/podman-machine-setup`
  uses to create or repair the rootful machine for local k3d clusters
- **[tmux-plugin-manager](https://github.com/tmux-plugins/tpm)**, cloned into
  `~/.tmux/plugins/tpm`
- **Rust toolchains**: `rustup` comes from Nix, the toolchains from rustup
- **prettier-plugin-go-template**, installed per project:
  `npm install --save-dev prettier prettier-plugin-go-template`

## Installation

### Both machines

1. **Clone this repository** to `~/dotfiles`:

    ```bash
    git clone --recurse-submodules ssh://git@codeberg.org/example-org/dotfiles.git ~/dotfiles
    ```

1. **Git identity**: copy `git/.gitconfig.local.example` to
   `git/.gitconfig.local` (gitignored) and fill it in; Home Manager links it to
   `~/.gitconfig.local`.

### workstation (NixOS)

1. **Switch to the flake**. The first time, flakes aren't enabled yet and the
   hostname isn't `workstation` yet, so both are spelled out:

    ```bash
    sudo nixos-rebuild switch --flake ~/dotfiles#workstation \
        --option experimental-features 'nix-command flakes'
    ```

    From then on: `sudo nixos-rebuild switch --flake ~/dotfiles`.

1. **Log out and back in** so zsh becomes the login shell.

`hosts/workstation/hardware-configuration.nix` is generated; if the disks change,
regenerate it with
`nixos-generate-config --show-hardware-config > hosts/workstation/hardware-configuration.nix`.

### macOS

1. **Install Nix** (multi-user) with flakes enabled:

    ```bash
    sh <(curl --proto '=https' --tlsv1.2 -L https://nixos.org/nix/install) --daemon
    mkdir -p ~/.config/nix
    echo 'experimental-features = nix-command flakes' >> ~/.config/nix/nix.conf
    ```

1. **Install the Homebrew leftovers**:

    ```bash
    brew install podman
    brew install --cask ghostty session-manager-plugin
    ```

1. **Coming from the Stow setup**: Home Manager won't overwrite files it
   doesn't own, so remove the old links first, from the old checkout
   (before pulling this version: Stow only unlinks what the package still
   contains, and `wezterm/` and the zsh plugin submodules are gone here):

    ```bash
    cd ~/dotfiles && stow -D zsh tmux git nvim curl wezterm
    git pull
    brew uninstall --cask wezterm
    ```

1. **Switch to Home Manager**:

    ```bash
    nix run home-manager/release-26.11 -- switch --flake ~/dotfiles
    ```

    From then on: `home-manager switch --flake ~/dotfiles`. It picks the
    `homeConfigurations` entry named after `$USER`.

1. **Clean up Homebrew**: `brew uninstall` the formulae Nix now provides (see
   `home/common.nix`) so there's one copy of each. If your login shell is
   Homebrew's zsh, `chsh -s /bin/zsh` first.

### After either

1. **Rust toolchain**:

    ```bash
    rustup default stable
    rustup component add rust-analyzer
    ```

1. **tmux plugins**:

    ```bash
    git clone https://github.com/tmux-plugins/tpm ~/.tmux/plugins/tpm
    ```

    Then start tmux and press `C-b I`.

1. **Claude Code login** (also used by agentic.nvim's ACP bridge; no API key
   needed): `claude /login`

## Updating

```bash
cd ~/dotfiles
git pull
git submodule update --init --recursive
nix flake update                                  # bump nixpkgs, Home Manager, nixos-hardware
sudo nixos-rebuild switch --flake ~/dotfiles      # workstation
home-manager switch --flake ~/dotfiles            # Mac
```

Commit `flake.lock` after `nix flake update` so both machines stay on the same
package set.

Flakes only see files git tracks: `git add` a new file before rebuilding, or
Nix won't find it.
