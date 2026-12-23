# Dotfiles

Dotfiles for **workstation** (NixOS, GNOME) and the work Mac: a Nix flake with
[Home Manager](https://github.com/nix-community/home-manager). The configs stay
plain files that Home Manager links straight to this checkout, so it must be
cloned to **`~/dotfiles`**, and edits to them apply without a rebuild. `.nix`
changes need `nixos-rebuild switch --flake ~/dotfiles --sudo` on workstation, or
`home-manager switch --flake ~/dotfiles` on the Mac.

## Layout

- `flake.nix`: workstation's NixOS config and the Mac's Home Manager config
- `hosts/workstation/`: workstation's system config
- `home/`: Home Manager; `common.nix` for both machines, `linux.nix`,
  `darwin.nix`
- Every other directory mirrors where its files land in `$HOME`
  (`nvim/.config/nvim` → `~/.config/nvim`)

Rose Pine (Main) throughout: Ghostty, tmux and nvim.

## Dependencies

Everything Nix can install is declared in `home/common.nix`, `home/linux.nix`,
`home/darwin.nix` or `hosts/workstation/configuration.nix`. Not managed by Nix:

- macOS, from Homebrew: the `ghostty` and `session-manager-plugin` casks,
  `podman` (for `scripts/infra/podman-machine-setup`), and `bdw-gc` and `pcre2`
  (tmux-fingers' prebuilt binary links against them)
- [tmux-plugin-manager](https://github.com/tmux-plugins/tpm), cloned into
  `~/.tmux/plugins/tpm`
- Rust toolchains, through Nix's `rustup`
- Guild Wars mods (workstation), set up by hand
- kiro-cli (work Mac): `curl -fsSL https://cli.kiro.dev/install | bash`
- prettier-plugin-go-template, per project:
  `npm install --save-dev prettier prettier-plugin-go-template`
