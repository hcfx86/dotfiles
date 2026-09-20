#!/usr/bin/env bash
set -uo pipefail
. ~/.config/sway/scripts/sway_common.sh
guard_single_wofi

# wpctl has no "list sources" command, so scrape the Sources: block from
# `wpctl status`, stopping at Filters: - Video sources (e.g. a webcam) have
# their own Sources: header further down and shouldn't leak into the menu.
# 559px fits the longest current source name ("Ryzen HD Audio Controller
# Digital Microphone (current)") in wofi's Roboto 15 font (wofi/style.css)
# with room for the window chrome. Bump this if a future device has a
# longer name, or if you change that font.
wpctl_menu Sources Filters 559 "Audio Input"
