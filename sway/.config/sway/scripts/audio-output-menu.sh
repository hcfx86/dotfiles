#!/usr/bin/env bash
set -uo pipefail
. ~/.config/sway/scripts/sway_common.sh
guard_single_wofi

# wpctl has no "list sinks" command, so scrape the Sinks: block from
# `wpctl status`, stopping at Sources: - the Video section further down has
# its own Sinks: header and shouldn't leak into the menu.
# 465px fits the longest current sink name ("Ryzen HD Audio Controller
# Speaker (current)") in wofi's Roboto 15 font (wofi/style.css) with room
# for the window chrome. Bump this if a future device has a longer name,
# or if you change that font.
wpctl_menu Sinks Sources 465 "Audio Output"
