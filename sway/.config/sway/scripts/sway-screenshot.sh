#!/usr/bin/env bash

set -uo pipefail

options=("✂️ Crop Selection" "🪟 current workspace" "🖥️ Full Screen")

choice=$(printf '%s\n' "${options[@]}" | ~/.config/sway/scripts/wofi-launcher.sh --dmenu --width=225 --height=200 --prompt "Screenshot")

case "$choice" in
    *"Crop Selection")
        grim -g "$(slurp)" - | swappy -f -
        ;;
    *"Current Workspace")
        # Automatically detect the focused monitor via swaymsg
        FOCUSED=$(swaymsg -t get_outputs | jq -r '.[] | select(.focused) | .name')
        grim -o "$FOCUSED" - | swappy -f -
        ;;
    *"Full Screen")
        grim - | swappy -f -
        ;;
esac
