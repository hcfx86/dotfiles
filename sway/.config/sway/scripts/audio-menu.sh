#!/usr/bin/env bash
set -uo pipefail
. ~/.config/sway/scripts/sway_common.sh

# wpctl_menu's start/stop headers, wofi width and prompt for each
# direction. Widths fit the longest current device name in wofi's Roboto
# 15 font (wofi/style.css) with room for the window chrome - bump if a
# future device has a longer name, or if you change that font.
case "${1:-}" in
    input) wpctl_menu Sources Filters 500 "Audio Input" ;;
    output) wpctl_menu Sinks Sources 600 "Audio Output" ;;
    *)
        echo "usage: audio-menu.sh {input|output}" >&2
        exit 1
        ;;
esac
