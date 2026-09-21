#!/usr/bin/env bash
set -uo pipefail
# swayr spawns its configured menu executable directly (see
# swayr/config.toml's [menu]), bypassing wofi-launcher.sh's --monitor
# pinning, so without this it opens on whichever output currently has
# focus. This stands in for wofi in that config to restore the pin to
# $external_main, same as every other wofi call site.
. ~/.config/sway/scripts/sway_common.sh

monitor=$(resolve_output_name "$external_main")
monitor=${monitor:-$laptop_screen}

exec wofi --monitor="$monitor" "$@"
