#!/bin/sh
# SDDM's SessionCommand. The greeter's kwin is kept alive (showing the
# wallpaper) until told to go, so the screen isn't black while SDDM sets up
# the session: signal it via the handoff file its CompositorCommand watches
# (see sddm.conf.d/10-wayland.conf), then wait for it to release
# /dev/dri/card0, since until it does sway dies with "Could not take
# device: Device or resource busy".
handoff=/tmp/sddm-handoff
touch "$handoff"
i=0
while pgrep -u sddm kwin >/dev/null && [ "$i" -lt 100 ]; do
    sleep 0.05
    i=$((i + 1))
done
rm -f "$handoff"

# .zshenv only extends PATH for interactive shells, so without this the
# session can't find swayrd (~/.cargo/bin).
# shellcheck disable=SC1091
[ -f "$HOME/.cargo/env" ] && . "$HOME/.cargo/env"

exec /etc/sddm/wayland-session "$@"
