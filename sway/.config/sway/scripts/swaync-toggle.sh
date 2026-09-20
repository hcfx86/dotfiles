#!/bin/sh
# Opens the swaync control center on the monitor its waybar module was
# clicked on. swaync's --change-cc-monitor wants a literal connector name
# (e.g. DP-2), but sway output config identifies monitors by their stable
# make/model/serial description instead, since connector names can shift
# when a cable moves to a different port. Resolve whichever form waybar
# passes in down to the connector name swaync needs.
target="$1"

if [ -n "$target" ]; then
    connector=$(swaymsg -t get_outputs -r | jq -r --arg target "$target" '
        .[] | select(.name == $target or "\(.make) \(.model) \(.serial)" == $target) | .name
    ' | head -n1)
    [ -z "$connector" ] && connector="$target"
    swaync-client --change-cc-monitor "$connector"
fi

swaync-client -t -sw
