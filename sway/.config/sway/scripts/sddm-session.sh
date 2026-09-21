#!/bin/sh
# SDDM's SessionCommand. Wait for the greeter's compositor to release
# /dev/dri/card0 first, since until it does sway dies with "Could not take
# device: Device or resource busy".
#
# -x matches only "sway", not the swaybg the greeter spawns for its
# wallpaper; -u sddm keeps it from ever matching the session's own sway,
# which runs as the logged-in user.
i=0
while pgrep -u sddm -x sway >/dev/null && [ "$i" -lt 100 ]; do
    sleep 0.05
    i=$((i + 1))
done

# .zshenv only extends PATH for interactive shells, so without this the
# session can't find swayrd (~/.cargo/bin).
# shellcheck disable=SC1091
[ -f "$HOME/.cargo/env" ] && . "$HOME/.cargo/env"

exec /etc/sddm/wayland-session "$@"
