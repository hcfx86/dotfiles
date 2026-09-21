#!/usr/bin/env bash
set -uo pipefail
# swayr shells out to wofi itself (see swayr/config.toml [menu]), so
# without this guard holding $mod and repeatedly tapping Tab launches a
# new swayr/wofi instance per tap instead of reusing the open one.
. ~/.config/sway/scripts/sway_common.sh
guard_single_wofi

exec swayr switch-window
