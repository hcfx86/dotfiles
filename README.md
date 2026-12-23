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

- **macOS, from Homebrew**:
  - `ghostty` cask
  - `session-manager-plugin` cask, for `aws ssm start-session`
  - `podman`, for `scripts/infra/podman-machine-setup` (local k3d clusters)
  - `bdw-gc` and `pcre2`, which tmux-fingers' prebuilt binary links against
- **[tmux-plugin-manager](https://github.com/tmux-plugins/tpm)**, cloned into
  `~/.tmux/plugins/tpm`
- **Guild Wars mods** (workstation): see [Guild Wars mods][rb-gw]
- **Rust toolchains**: `rustup` comes from Nix, the toolchains from rustup
- **kiro-cli** (work Mac): `curl -fsSL https://cli.kiro.dev/install | bash`
- **prettier-plugin-go-template**, installed per project:
  `npm install --save-dev prettier prettier-plugin-go-template`

## Runbooks

Installing, updating, rolling back and troubleshooting both machines are in
the private [runbooks repo][rb] (`example-org/runbooks`); read them on GitHub
before this repo is cloned:

- [Installing][rb-install]: a fresh workstation or Mac, and workstation's disk layout and
  ephemeral root
- [Updating][rb-update]: packages, rollbacks, release upgrades, everything
  outside Nix, cleanup
- [Troubleshooting the Mac][rb-mac]
- [Guild Wars mods][rb-gw]

[rb]: https://github.com/example-org/runbooks/blob/main/workstations/README.md
[rb-install]: https://github.com/example-org/runbooks/blob/main/workstations/install.md
[rb-update]: https://github.com/example-org/runbooks/blob/main/workstations/updating.md
[rb-mac]: https://github.com/example-org/runbooks/blob/main/workstations/troubleshooting-mac.md
[rb-gw]: https://github.com/example-org/runbooks/blob/main/workstations/guild-wars-mods.md
