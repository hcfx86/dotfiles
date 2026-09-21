# SDDM greeter setup

`10-wayland.conf` is stowed into `/etc` (see the repo README's Installation
section). It points `CompositorCommand` at sway and `SessionCommand` at
`sway/.config/sway/scripts/sddm-session.sh`.

The greeter's own sway config, the snippets it shares with the session, and the
wallpaper are **installed rather than stowed**, because the greeter runs as the
`sddm` user and cannot read a `0700` home — see
[`system/README.md`](../system/README.md).

Everything below is about the greeter *theme*, which is a hand-installed
third-party package rather than part of these dotfiles.

## Install the theme

[sddm-rose-pine](https://github.com/lwndhrst/sddm-rose-pine) isn't packaged for
apt. `10-wayland.conf` already selects it under `[Theme]`, so it only needs to be
present in SDDM's theme directory:

```bash
git clone https://github.com/lwndhrst/sddm-rose-pine.git
sudo mv sddm-rose-pine /usr/share/sddm/themes
```

## Patch it for Qt6

Debian's SDDM is Qt6-only, but the theme is written for Qt5. Without
`QtVersion=6` SDDM looks for the missing `/usr/bin/sddm-greeter` and silently
falls back to the default theme; `QtGraphicalEffects` no longer exists in Qt6;
and Qt6 passes empty `theme.conf` values (`FontSize=`, `HeaderText=`) to QML as
`undefined` instead of `""`, so the theme's `!== ""` checks zero out the font
size and collapse the login form layout. Qt6's per-state palettes also leave the
disabled user-icon button with an opaque black background, the hidden user
`ComboBox` leaks the first letter of the username next to the icon, and the
default placeholder text colour is unreadable on the dark fields.

Needs `qml6-module-qt5compat-graphicaleffects`:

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

## Wallpaper

The theme needs its background inside the theme directory, so it gets a symlink
to the shared image plus a `theme.conf.user` override, leaving the upstream
`theme.conf` untouched. Both commands are in
[`system/README.md`](../system/README.md#the-wallpaper), which is also where the
image itself is installed from — keeping one file behind the greeter, the
session and gtklock.
