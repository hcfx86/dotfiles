#!/usr/bin/env bash
set -uo pipefail
# Opens the swaync control center on the monitor its waybar module was
# clicked on. swaync's --change-cc-monitor wants a literal connector name
# (e.g. DP-2), but waybar passes a "make model serial" descriptor (see
# resolve_output_name in sway_common.sh) since connector names can shift
# when a cable moves to a different port. Resolve whichever form waybar
# passes in down to the connector name swaync needs.
. ~/.config/sway/scripts/sway_common.sh

target="${1:-}"

if [[ -n $target ]]; then
    connector=$(resolve_output_name "$target")
    [[ -z $connector ]] && connector="$target"
    swaync-client --change-cc-monitor "$connector"
fi

swaync-client -t -sw
