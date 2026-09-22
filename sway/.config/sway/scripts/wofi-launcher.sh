#!/usr/bin/env bash
set -uo pipefail
# Pins every wofi popup to one monitor regardless of which output is
# currently focused: $external_main when it's connected, otherwise the
# laptop panel. All wofi call sites go through this instead of invoking
# wofi directly - the drun launcher, the wifi/audio/power menus, and
# swayr, which spawns its configured menu executable itself (see
# swayr/config.toml's [menu]) and would otherwise bypass the pin.
. ~/.config/sway/scripts/sway_common.sh

# Takes $wofi_lock (sway_common.sh) before the swaymsg call below, so the
# check can't be overtaken by a second tap. wofi inherits fd 9 across the exec,
# holding the lock for exactly as long as the menu and releasing it even if
# wofi is killed. Bailing rather than waiting: on held-$mod key repeat,
# waiting would queue a menu per tap to dismiss one by one.
#
# WOFI_ALLOW_CONCURRENT opts out, for a second prompt within one
# already-guarded flow (wifi-menu.sh's password prompt), where a menu
# already being up is expected rather than a double-trigger.
if [[ -z ${WOFI_ALLOW_CONCURRENT:-} ]]; then
    exec 9>"$wofi_lock"
    flock -n 9 || exit 0
fi

monitor=$(resolve_output_name "$external_main")
monitor=${monitor:-$laptop_screen}

exec wofi --monitor="$monitor" "$@"
