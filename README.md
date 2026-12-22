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
- **Guild Wars mods** (workstation): see [Guild Wars mods](#guild-wars-mods)
- **Rust toolchains**: `rustup` comes from Nix, the toolchains from rustup
- **kiro-cli** (work Mac): `curl -fsSL https://cli.kiro.dev/install | bash`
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

1. **Switch to the flake**. The first time, the hostname isn't `workstation` yet,
   so the config is named explicitly:

    ```bash
    nixos-rebuild switch --flake ~/dotfiles#workstation --sudo
    ```

    From then on: `nixos-rebuild switch --flake ~/dotfiles --sudo`. Run it as
    yourself, not under `sudo`, so root never writes to this repo.

1. **Log out and back in** so zsh becomes the login shell.

#### Disk layout and ephemeral root

`hosts/workstation/disko.nix` declares the disk: a 1 GB EFI partition and an LVM
volume group (`pool`) with ext4 volumes for `/nix`, `/home` and `/persist`,
plus swap. Part of the group is left unallocated, so a volume can grow while
the system runs: `sudo lvextend -r -L +20G pool/home`.

`/` is a tmpfs and `/etc` a read-only overlay, so anything written outside
`/home`, `/nix` and the paths listed under "Ephemeral root" in
`hosts/workstation/configuration.nix` is gone after a reboot.

- **Fresh install**: from a NixOS live USB, run disko with the flake (this
  wipes the disk), restore `/persist`, then `nixos-install --flake`. Every
  persisted path must exist under `/persist` (copy it from a backup, or `mkdir`
  it if there's none); a missing one fails the boot. `/persist/secrets/user.hash`
  must hold the login password hash (`mkpasswd`), and `/persist/etc/machine-id`
  the machine ID.
- **To keep something new**, copy it into `/persist` at the same path first,
  then add it to the list and rebuild.
- **To find what would be lost**, `sudo find / -xdev -type f` lists every
  file on the tmpfs.
- **Changing the password**: write a new hash to `/persist/secrets/user.hash`;
  `passwd` can't edit the read-only `/etc`.

`hosts/workstation/hardware-configuration.nix` is generated without filesystems,
since disko provides them. Regenerate it with
`nixos-generate-config --no-filesystems --show-hardware-config > hosts/workstation/hardware-configuration.nix`.

#### Guild Wars mods

The Steam copy of Guild Wars runs under Proton. GWToolbox++ and texture packs
load from DLLs next to `Gw.exe` when the game starts, instead of being injected
into it once it's running. Late injection crashes Guild Wars often under Wine,
and from outside Proton's container it can't see the game at all. The layout
follows [GuildWarsDeck](https://github.com/McPeyen/GuildWarsDeck), set up by
hand once. Everything lives in `~/.local/share/Steam/steamapps/common/Guild Wars`:

- `version.dll`: [Ultimate ASI Loader](https://github.com/ThirteenAG/Ultimate-ASI-Loader)
  (32-bit), which loads every `.asi` file in the folder at startup.
- `GWToolbox.asi`: [GWToolbox++](https://github.com/gwdevhub/GWToolboxpp)'s
  `GWToolboxdll.dll`, renamed. Toolbox updates it itself.
- `d3d9.dll`: [gMod](https://github.com/gwdevhub/gMod)'s `gMod.dll`, renamed. It
  sits in front of Proton's DXVK `d3d9.dll` and swaps in the textures from the
  packs in `modlist.txt`.
- `modlist.txt`: one pack per line, as a full Windows path with CRLF line
  endings. Proton maps the Steam folder to `S:`.
- `Borderless Cartography Made Easy 2015 1.3.tpf`: the world map texture pack
  GuildWarsDeck uses, from
  [its author's page](https://wiki.guildwars.com/wiki/User:Ruine_Eternelle/Borderless_Cartography_Made_Easy).

1. **Download the DLLs**:

    ```bash
    cd ~/.local/share/Steam/steamapps/common/"Guild Wars"
    curl -fsSLO https://github.com/ThirteenAG/Ultimate-ASI-Loader/releases/download/Win32-latest/version-Win32.zip
    nix run nixpkgs#unzip -- -o version-Win32.zip version.dll && rm version-Win32.zip
    curl -fsSL -o GWToolbox.asi https://github.com/gwdevhub/GWToolboxpp/releases/latest/download/GWToolboxdll.dll
    curl -fsSL -o d3d9.dll https://github.com/gwdevhub/gMod/releases/latest/download/gMod.dll
    ```

1. **Add the texture pack**: download the `.tpf` into the same folder, then:

    ```bash
    printf 'S:\\steamapps\\common\\Guild Wars\\%s\r\n' 'Borderless Cartography Made Easy 2015 1.3.tpf' >modlist.txt
    ```

1. **Set Guild Wars' launch options** in Steam (Properties > General). Wine
   prefers its own built-in `version` and `d3d9`, so without the override it
   skips the two DLLs above:

    ```text
    WINEDLLOVERRIDES="version,d3d9=n,b" ~/dotfiles/scripts/infra/game %command%
    ```

Toolbox's settings stay in the Proton prefix, under
`steamapps/compatdata/29720/pfx/drive_c/users/steamuser/Documents/GWToolboxpp`.
Deleting the prefix, or Steam's "Delete Proton files", loses them. To take
everything out, delete the files listed above and the `WINEDLLOVERRIDES` part of
the launch options.

### macOS

1. **Install Nix** (multi-user) with flakes enabled:

    ```bash
    sh <(curl --proto '=https' --tlsv1.2 -L https://nixos.org/nix/install) --daemon
    mkdir -p ~/.config/nix
    echo 'experimental-features = nix-command flakes' >> ~/.config/nix/nix.conf
    ```

1. **Install the Homebrew packages**:

    ```bash
    brew install podman bdw-gc pcre2
    brew install --cask ghostty session-manager-plugin
    ```

1. **Switch to Home Manager**:

    ```bash
    nix run home-manager/release-26.11 -- switch --flake ~/dotfiles
    ```

    From then on: `home-manager switch --flake ~/dotfiles`. It picks the
    `homeConfigurations` entry named after `$USER`.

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

## Day to day

- **Plain config files** (zsh, tmux, nvim, Ghostty, ...) are linked straight
  to this checkout, so an edit applies as soon as the program reloads: `exec
  zsh`, `C-b r` in tmux, `Ctrl+Shift+,` in Ghostty (`Cmd+Shift+,` on the Mac),
  `:restart` in nvim.
- **`.nix` files** need a rebuild: `nixos-rebuild switch --flake ~/dotfiles
  --sudo` on workstation, `home-manager switch --flake ~/dotfiles` on the Mac.
- **New files** must be `git add`ed before rebuilding: flakes only see files
  git tracks.

## Updating

### Packages

`flake.lock` pins every flake input for both machines. Update on workstation and
let the Mac follow the committed lock:

```bash
# workstation
cd ~/dotfiles
nix flake update                               # or one input: nix flake update nixpkgs
nixos-rebuild switch --flake ~/dotfiles --sudo # system + home in one go
git commit -m "chore: flake update" flake.lock && git push

# Mac
cd ~/dotfiles && git pull
home-manager switch --flake ~/dotfiles
```

Security fixes are backported to the release branch, so running this weekly
or so is enough. To see what an update changes before switching:

```bash
nixos-rebuild build --flake ~/dotfiles && nix store diff-closures /run/current-system ./result
```

### Rolling back

- **workstation**: `nixos-rebuild switch --rollback --sudo`, or pick an older entry in
  the boot menu. Home Manager rolls back with the system.
- **Mac**: `home-manager generations` lists them; run the `activate` script of
  the one to go back to. Or `git revert` the `flake.lock` commit and switch.

Old generations are kept for 30 days (see Cleanup).

### Release upgrades

NixOS releases every May and November, and each release gets fixes until about
a month after the next one. To move to a new release:

1. In `flake.nix`, change both branches together: `nixos-26.11` and
   `release-26.11` become e.g. `nixos-27.05` and `release-27.05` (Home Manager's
   release must match nixpkgs'). `nixpkgs-unstable` stays as it is.
1. Read the NixOS and Home Manager release notes.
1. `nix flake update`, rebuild, commit, switch the Mac.

Don't change `system.stateVersion` or `home.stateVersion`: they record what
the machine was first installed with, not what it runs.

### Outside Nix

`scripts/infra/dotfiles-update` (on `PATH`) runs everything in this section plus
the flake update and switch above, for whichever machine it's on. It doesn't
commit or pull. The individual commands, each on its own schedule:

- **Neovim plugins**: `:lua vim.pack.update()`, review and confirm, then
  commit `nvim/.config/nvim/nvim-pack-lock.json`. On the other machine, after
  pulling: `:restart`, then `:lua vim.pack.update(nil, { target = 'lockfile' })`
- **Treesitter parsers**: `:TSUpdate`
- **tmux plugins**: `C-b U` (TPM)
- **Rust toolchains**: `rustup update`
- **Mac Homebrew casks and podman**: `brew upgrade`
- **Framework firmware/BIOS** (workstation): `fwupdmgr refresh && fwupdmgr update`,
  or GNOME Software
- **Submodules**: `git submodule update --init --recursive` after a pull
- **Guild Wars mods** (workstation): GWToolbox++ updates itself. For the ASI loader or
  gMod, re-run their downloads from [Guild Wars mods](#guild-wars-mods)

Claude Code's self-updater is off in nixpkgs, so it only updates with
`nix flake update`.

### Cleanup

Nothing to run by hand:

- **workstation**: `nix.gc` runs weekly and deletes generations older than 30 days
  plus whatever they kept alive; the boot menu keeps the 10 newest entries so
  the 1 GB `/boot` can't fill up.
- **Mac**: a launchd job does the same every Sunday at 12:00, logging to
  `~/Library/Logs/nix-gc.log`.

To free space right away: `sudo nix-collect-garbage --delete-older-than 30d`
on workstation, the same without `sudo` on the Mac.

## Troubleshooting (Mac)

- **Nix gone after a macOS update**: updates can replace `/etc/zshrc` and drop
  the installer's block. `.zshenv` still puts the Nix profile on `PATH`, but
  completions and Nix's own variables need the block back:

    ```bash
    sudo tee -a /etc/zshrc >/dev/null <<'EOF'

    # Nix
    if [ -e '/nix/var/nix/profiles/default/etc/profile.d/nix-daemon.sh' ]; then
      . '/nix/var/nix/profiles/default/etc/profile.d/nix-daemon.sh'
    fi
    # End Nix
    EOF
    ```

- **Copying KeePassXC.app fails with "Operation not permitted"**: allow your
  terminal under System Settings > Privacy & Security > App Management, then
  switch again.
- **tmux-fingers does nothing**: run
  `~/.tmux/plugins/tmux-fingers/bin/tmux-fingers version`. A `dyld: Library not
  loaded` error means `bdw-gc` or `pcre2` is missing from Homebrew.
- **A tool behaves like an old version**: `which -a <tool>`. A copy in
  `~/go/bin`, `~/.cargo/bin`, `~/.local/bin` or Homebrew can shadow the Nix one.
