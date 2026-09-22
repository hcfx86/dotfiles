#!/usr/bin/env bash
set -uo pipefail
# Applies one of the three workspace layouts together with the gaps it
# wants. Shared by sway/config's $mode_layout picker ($mod+Shift+l) and
# waybar's layout module click (via sway-layout-cycle.sh), so both paths
# behave identically.
#
# Stacking goes through native sway and so only affects the focused
# container - swayr has no workspace-wide stacking command; the other two
# re-layout the whole workspace.
. ~/.config/sway/scripts/sway_common.sh

no_gaps="gaps inner current set 0, gaps outer current set 0"
restore_gaps="gaps inner current set $gaps_inner, gaps outer current set $gaps_outer"

case "${1:-}" in
    stacking) swaymsg "layout stacking, $no_gaps" ;;
    tabbed)
        swayr tab-workspace exclude-floating
        swaymsg "$no_gaps"
        ;;
    default)
        swayr tile-workspace exclude-floating
        swaymsg "$restore_gaps"
        ;;
    *)
        echo "usage: sway-layout-apply.sh {stacking|tabbed|default}" >&2
        exit 1
        ;;
esac

# sway emits no event for a layout change, so the waybar module watching
# for one (sway-layout.sh) would keep showing the previous layout. A tick
# is the IPC's own way to say "re-read". swayr's re-layouts do reparent
# containers and so would emit `window` move events, but stacking doesn't
# touch the tree at all - sent unconditionally so all three behave alike.
swaymsg -t send_tick >/dev/null
