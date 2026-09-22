#!/usr/bin/env bash
set -euo pipefail
# Moves the focused container in direction $1 (left/right/up/down), undoing
# it if that pushed the container onto a different workspace: at the
# workspace edge `move <direction>` hands it to the next output instead
# (swaywm/sway#8001), with no focus_wrapping-style option to opt out.
#
# All three commands go in one swaymsg call because sway arranges once per
# invocation - issued separately, the container visibly lands on the other
# output for a frame first. The undo pair are no-ops when the move stayed
# put, so they can be chained unconditionally rather than querying between.

direction=$1
con_id=$(swaymsg -t get_tree -r | jq '.. | objects | select(.focused == true) | .id')
before_ws=$(swaymsg -t get_workspaces -r | jq -r '.[] | select(.focused) | .name')

swaymsg "move $direction; move container to workspace $before_ws; [con_id=$con_id] focus"
