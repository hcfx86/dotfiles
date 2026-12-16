# Migrating the Mac from Stow + Homebrew

One-time steps to move the work Mac from the old setup (configs stowed into
`$HOME`, tools from Homebrew) to the Home Manager config in `home/darwin.nix`.
For a fresh Mac, follow the README's macOS section instead.

Run the steps in order, in one terminal session: between removing the Stow
links (step 3) and the first switch (step 5), new shells start without your
config. Nothing is uninstalled until step 8, after the new setup works.

They assume the Nix-based version of this repo is on `main` and pushed, and
that the Mac's checkout is still on an older, Stow-based commit.

## 1. Check the starting point

Read-only:

```bash
echo "$USER $HOME"               # must be inaki.dominguez /Users/inaki.dominguez, as in home/darwin.nix
dscl . -read "/Users/$USER" UserShell   # if it's Homebrew's zsh, see step 8
cd ~/dotfiles && git status -sb  # clean, on main
find ~ -maxdepth 3 -lname '*dotfiles*' 2>/dev/null   # the current Stow links
```

## 2. Install Nix

The official multi-user installer needs admin rights: it creates an APFS
volume for `/nix`, a `nix-daemon` launchd service and `_nixbld` build users.

```bash
sh <(curl --proto '=https' --tlsv1.2 -L https://nixos.org/nix/install) --daemon
```

Then, in a new terminal:

```bash
mkdir -p ~/.config/nix
echo 'experimental-features = nix-command flakes' >> ~/.config/nix/nix.conf
nix --version
```

## 3. Remove the Stow links

From the old checkout, before pulling: Stow only unlinks what a package still
contains, and the new version no longer has `wezterm/` or the zsh plugin
submodules. Unstowing a package that was never stowed is harmless.

```bash
cd ~/dotfiles
stow -D zsh tmux git nvim curl wezterm ai
find ~ -maxdepth 3 -lname '*dotfiles*' 2>/dev/null   # should print nothing now
```

Home Manager links `~/.gitconfig.local` from `git/.gitconfig.local` in the
repo. If yours is a regular file rather than a Stow link, move it there:

```bash
[ -f ~/.gitconfig.local ] && [ ! -L ~/.gitconfig.local ] && mv ~/.gitconfig.local ~/dotfiles/git/.gitconfig.local
```

## 4. Pull the Nix setup

```bash
git pull
git submodule update --init --recursive
```

Git leaves the checkouts of removed submodules behind as untracked
directories. Delete them and their git data:

```bash
git status --short   # expect zsh/zsh-autosuggestions, zsh/zsh-completions, foot/, swaync/, wofi/
rm -rf zsh/zsh-autosuggestions zsh/zsh-completions foot swaync wofi
rm -rf .git/modules/zsh .git/modules/foot .git/modules/swaync .git/modules/wofi
```

## 5. Switch to Home Manager

```bash
nix run home-manager/release-26.11 -- switch --flake ~/dotfiles
```

It picks `homeConfigurations."inaki.dominguez"` from `$USER`. The first run
downloads a few GB and may build the Claude ACP bridge locally. Afterwards,
`home-manager switch --flake ~/dotfiles` is enough.

If it stops at "Existing file ... would be clobbered", that file isn't a Stow
leftover: move it aside, or rerun with `-b backup` to have Home Manager rename
such files to `*.backup`.

## 6. Switch terminals

```bash
brew install --cask ghostty
brew list --formula podman &>/dev/null || brew install podman
brew list --cask session-manager-plugin &>/dev/null || brew install --cask session-manager-plugin
```

Open Ghostty: it reads `~/.config/ghostty/config`, linked by Home Manager. If
`~/Library/Application Support/com.mitchellh.ghostty/config` exists, Ghostty
loads that too, so empty or delete it.

## 7. Check the result

```bash
which -a nvim tmux git rg      # ~/.nix-profile/bin first
echo "$HISTSIZE"               # 5000000
ls -l ~/.zshrc ~/.config/nvim ~/.config/ghostty   # via /nix/store, ending in ~/dotfiles
ls ~/Library/Fonts/HomeManager # JetBrains Mono Nerd Font files
launchctl list | grep nix-gc   # the weekly garbage collection agent
```

## 8. Remove what Nix replaced

**Homebrew formulae.** This prints the installed formulae that Home Manager
now provides; `podman` stays on Homebrew:

```bash
for f in curl git tmux stow zsh-syntax-highlighting lesspipe cbonsai tree \
    git-lfs neovim stylua lua-language-server luacheck bash-language-server \
    prettier prettierd yamlfmt terraform terraform-ls tflint ruff \
    markdownlint-cli2 fzf ripgrep fd tree-sitter tree-sitter-cli go gopls \
    gofumpt golangci-lint delve jq awscli node pipx bash shellcheck shfmt \
    rustup gdb; do
    brew list --formula "$f" &>/dev/null && printf '%s ' "$f"
done; echo
```

If `node` is in the list, do the `npm uninstall` under **Claude Code** below
first. Then `brew uninstall` the printed formulae; Homebrew refuses to remove
one that something else still needs.

If step 1 showed Homebrew's zsh as the login shell, switch to the system one
before removing it:

```bash
chsh -s /bin/zsh
brew uninstall zsh
```

**Casks.** WezTerm is replaced by Ghostty. Home Manager copies KeePassXC.app
into `~/Applications/Home Manager Apps`, so a Homebrew copy is a duplicate:

```bash
brew uninstall --cask wezterm
brew list --cask keepassxc &>/dev/null && brew uninstall --cask keepassxc
```

**Claude Code.** The Nix copy is first on `PATH`; remove the others so
there's one (`which -a claude` lists them). Unlike the native install, it
doesn't update itself: it moves with `nix flake update`.

```bash
which -a claude claude-agent-acp
npm uninstall -g @anthropic-ai/claude-code @agentclientprotocol/claude-agent-acp
brew list --cask claude-code &>/dev/null && brew uninstall --cask claude-code
```

If `which -a` still lists `~/.local/bin/claude`, that's the native installer's
copy; delete it too.

**`go install`ed tools.** `~/go/bin` comes before the Nix profile on `PATH`,
so old copies would shadow the Nix ones:

```bash
which -a gofumpt goimports golangci-lint
rm -f ~/go/bin/gofumpt ~/go/bin/goimports ~/go/bin/golangci-lint
```

**Rust.** The curl-installed rustup (`~/.cargo/bin/rustup`) and the Nix one
share `~/.rustup`, and the Nix one is first on `PATH`, so both keep working.
To keep only the Nix one, uninstall the other by its full path (plain
`rustup` now runs the Nix one), then reinstall the toolchain. This also
deletes `~/.cargo`, including anything `cargo install`ed:

```bash
~/.cargo/bin/rustup self uninstall
rustup default stable
rustup component add rust-analyzer
```

## Troubleshooting

**Nix gone after a macOS update.** Updates can replace `/etc/zshrc` and drop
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

**Copying KeePassXC.app fails with "Operation not permitted".** Allow your
terminal under System Settings > Privacy & Security > App Management, then
switch again.

**tmux misbehaves when attaching to a server from before the switch**
(protocol version mismatch, wrong colors). That server is Homebrew's tmux;
`tmux kill-server` ends all sessions, and the next `tmux` starts the Nix one.

**Going back to Stow.** Reinstall any Homebrew formulae removed in step 8,
then:

```bash
home-manager uninstall
cd ~/dotfiles && git checkout fab070a   # the last Stow-based commit
stow zsh tmux git nvim curl wezterm
```
