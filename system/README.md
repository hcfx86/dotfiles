# System files: installed, not stowed

Everything in this directory is copied into place with `sudo install`. Unlike
every other package in this repo, it is **not** a Stow package — running
`stow system` would break the login screen.

## Why not Stow

Stow deploys by symlinking back into the repo, so a stowed `/etc/foo` resolves
through `/home/user`, which is `drwx------`. Any process that is neither `user`
nor root therefore cannot read it.

That is fine for `sddm/etc/sddm.conf.d/10-wayland.conf`, because SDDM's own
daemon reads it as root. It is fatal for everything here: SDDM runs
`CompositorCommand` as the **`sddm`** user, so the greeter's compositor config,
the snippets it includes, and the wallpaper it paints must all be real files in
system directories.

The alternative was loosening `/home/user` to `0711` so stow symlinks resolve for
everyone. That was rejected deliberately: it would make the whole dotfiles tree
readable to every local account to solve a three-file problem.

The cost of this choice is that these files are copies, so **editing the repo
alone changes nothing** — re-run the install command below after every edit.

## What goes where

| Repo file | Installed to | Read by |
| --- | --- | --- |
| `sway-greeter.conf` | `/etc/sddm/sway-greeter.conf` | greeter compositor (as `sddm`) |
| `45-wallpaper.conf` | `/etc/sway/config.d/45-wallpaper.conf` | greeter **and** session |
| `60-input.conf` | `/etc/sway/config.d/60-input.conf` | greeter **and** session |

The two `config.d` snippets are the single definition of the wallpaper and of
the keyboard/touchpad settings. The session picks them up through the
`include /etc/sway/config.d/*` at the top of `sway/.config/sway/config`; the
greeter includes them by name, rather than globbing the directory, so it does
not also pull in Debian's `40-sway-background.conf` or the
`systemctl --user import-environment` in `50-systemd-user.conf`.

`sway/.config/sway/config` therefore carries no `output * bg` line and no
`input` block: both live here, so the login screen and the session cannot drift
apart. This is also what gives the greeter tap-to-click and the `es,us` layout,
which a compositor reading its input settings from a per-user config could not
do — the `sddm` user has no such config and would fall through to libinput's
defaults.

## Install

```bash
cd ~/dotfiles
sudo install -Dm644 system/sway-greeter.conf /etc/sddm/sway-greeter.conf
sudo install -Dm644 system/45-wallpaper.conf /etc/sway/config.d/45-wallpaper.conf
sudo install -Dm644 system/60-input.conf /etc/sway/config.d/60-input.conf
```

## The wallpaper

The greeter cannot read `$HOME`, so the wallpaper cannot live there at all.
`/usr/local/share/backgrounds/` is the one location every consumer points at:

```bash
cd ~/dotfiles
sudo install -Dm644 wallpaper/building.jpg /usr/local/share/backgrounds/building.jpg
sudo install -Dm644 wallpaper/building-blur.jpg /usr/local/share/backgrounds/building-blur.jpg
```

The greeter theme ships this same image as its default `background.jpg` (see
[`sddm/README.md`](../sddm/README.md#wallpaper)), so a fresh clone of the theme
needs no extra step.

`wallpaper/` in the repo is the git master and is not stowed. To change
the wallpaper, replace the file there, regenerate the blurred copy (see the
Theming section of the root README), and re-run the two `install` commands.
Then override the theme's bundled default with a `theme.conf.user`, pointing it
at the installed image through a **symlink** rather than a copy, so it follows
any later change too:

```bash
sudo ln -sfn /usr/local/share/backgrounds/building.jpg \
    /usr/share/sddm/themes/sddm-rose-pine/building.jpg
printf '[General]\nBackground="building.jpg"\n' | \
    sudo tee /usr/share/sddm/themes/sddm-rose-pine/theme.conf.user
```

Both files are untracked by the theme's repo, so they survive a `git pull` of
the theme. Once the override is in place, one image file backs all four
consumers: the sway session and the greeter compositor via `45-wallpaper.conf`,
the greeter theme via the symlink, and gtklock via `building-blur.jpg` in
`gtklock/.config/gtklock/style.css`.
