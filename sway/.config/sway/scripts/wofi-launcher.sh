#!/usr/bin/env bash
set -uo pipefail
# Pins every wofi popup to one monitor regardless of which output is
# currently focused: $external_main when it's connected, otherwise the
# laptop panel. All wofi call sites (drun launcher, wifi/audio/power menus)
# go through this instead of invoking wofi directly.
. ~/.config/sway/scripts/sway_common.sh

monitor=$(resolve_output_name "$external_main")
[[ -z $monitor ]] && monitor="$laptop_screen"

exec wofi --monitor="$monitor" "$@"
