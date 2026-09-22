#!/usr/bin/env bash

set -uo pipefail

options=("Crop Selection" "Current workspace" "Full Screen")

if [ ! -v 1 ]; then
    choice=$(printf '%s\n' "${options[@]}" | ~/.config/sway/scripts/wofi-launcher.sh --dmenu --width=225 --height=200 --prompt "Screenshot")
else
    choice=$1
fi

case "$choice" in
    "Crop Selection")
        grim -g "$(slurp)" - | swappy -f -
        ;;
    "Current Workspace")
        # Automatically detect the focused monitor via swaymsg
        FOCUSED=$(swaymsg -t get_outputs | jq -r '.[] | select(.focused) | .name')
        grim -o "$FOCUSED" - | swappy -f -
        ;;
    "Full Screen")
        grim - | swappy -f -
        ;;
esac
