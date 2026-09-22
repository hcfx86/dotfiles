#!/usr/bin/env bash
set -uo pipefail
# waybar layout module's on-click: steps through the same three layouts as
# sway/config's $mode_layout picker ($mod+Shift+l), in that order.
#
# Anything that isn't already stacked or tabbed (a split workspace, or a
# focused floating window) enters the cycle at stacking.
. ~/.config/sway/scripts/sway_common.sh

case "$(current_layout)" in
    none | empty) exit 0 ;;
    stacked) next=tabbed ;;
    tabbed) next=default ;;
    *) next=stacking ;;
esac

exec ~/.config/sway/scripts/sway-layout-apply.sh "$next"
