#!/usr/bin/env bash
set -euo pipefail
# sway resets every keyboard to the first xkb_layout entry on reload;
# capture the active layout first and restore it afterwards.
idx=$(swaymsg -t get_inputs -r | jq '[.[] | select(.type=="keyboard")][0].xkb_active_layout_index')
swaymsg reload
swaymsg input type:keyboard xkb_switch_layout "$idx"
