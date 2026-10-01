# SDDM greeter setup

`10-wayland.conf` is stowed into `/etc` (see the repo README's Installation
section). It points `CompositorCommand` at sway and `SessionCommand` at
`sway/.config/sway/scripts/sddm-session.sh`.

The greeter's own sway config, the snippets it shares with the session, and the
wallpaper are **installed rather than stowed**, because the greeter runs as the
`sddm` user and cannot read a `0700` home — see
[`system/README.md`](../system/README.md).

Everything below is about the greeter *theme*, which lives in its own repo
rather than in these dotfiles.

## Install the theme

The theme is [example-org/sddm-rose-pine-qt6](https://github.com/example-org/sddm-rose-pine-qt6),
a fork of [sddm-rose-pine](https://github.com/lwndhrst/sddm-rose-pine) patched
for Debian's Qt6-only SDDM (its README lists the fixes). Needs
`qml6-module-qt5compat-graphicaleffects`. `10-wayland.conf` already selects it
under `[Theme]`, so it only needs to be present in SDDM's theme directory:

```bash
sudo git clone https://github.com/example-org/sddm-rose-pine-qt6.git \
    /usr/share/sddm/themes/sddm-rose-pine
```

To update it later, `sudo git -C /usr/share/sddm/themes/sddm-rose-pine pull`.

## Wallpaper

The fork bundles the login wallpaper as its default `background.jpg`, a copy of
`wallpaper/building.jpg`, so a plain clone is a complete install. When the
wallpaper changes, don't update the fork: override the default locally with a
`theme.conf.user` instead — see
[`system/README.md`](../system/README.md#the-wallpaper).
