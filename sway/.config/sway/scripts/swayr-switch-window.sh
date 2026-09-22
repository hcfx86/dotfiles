#!/usr/bin/env bash
set -uo pipefail
# Drops the tap before swayr is started when a menu is already up - see
# wofi_menu_idle for why guarding inside wofi-launcher.sh isn't enough.
. ~/.config/sway/scripts/sway_common.sh
wofi_menu_idle || exit 0

exec swayr switch-window
