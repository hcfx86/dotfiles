#!/usr/bin/env bash
set -uo pipefail
# Pins every wofi popup to one monitor regardless of which output is
# currently focused: $external_main when it's connected, otherwise the
# laptop panel. All wofi call sites go through this instead of invoking
# wofi directly - the drun launcher, the wifi/audio/power menus, and
# swayr, which spawns its configured menu executable itself (see
# swayr/config.toml's [menu]) and would otherwise bypass the pin.
. ~/.config/sway/scripts/sway_common.sh

monitor=$(resolve_output_name "$external_main")
monitor=${monitor:-$laptop_screen}

exec wofi --monitor="$monitor" "$@"
