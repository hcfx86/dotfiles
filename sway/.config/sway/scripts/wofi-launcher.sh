#!/bin/sh
# Pins every wofi popup to one monitor regardless of which output is
# currently focused: the Dell monitor when it's connected (matched the same
# way sway's own output config identifies it: make/model/serial, since the
# connector name like DP-3 isn't stable across ports), otherwise the laptop
# panel. All wofi call sites (drun launcher, wifi/audio/power menus) go
# through this instead of invoking wofi directly.
monitor=$(swaymsg -t get_outputs -r | jq -r '
    .[] | select(.make == "Dell Inc." and .model == "DELL U2724DE" and .serial == "MONITOR-SERIAL-1" and .active) | .name
' | head -1)
[ -z "$monitor" ] && monitor="eDP-1"

exec wofi --monitor="$monitor" "$@"
