#!/usr/bin/env bash
set -uo pipefail
# Themed replacement for waybar's built-in GTK popover menu (menu-file/menu-actions),
# which ignores style.css and can't be made to match the bar.
. ~/.config/sway/scripts/sway_common.sh
guard_single_wofi

options=(Suspend Hibernate Reboot Shutdown)
# 220px fits the longest option ("Hibernate") in wofi's Roboto 15 font
# (wofi/style.css) with room for the window chrome. Remeasure and update
# if you change that font or the options grow a longer entry.
choice=$(printf '%s\n' "${options[@]}" | ~/.config/sway/scripts/wofi-launcher.sh --dmenu --width=220 --lines=4 --prompt "Power")

case "$choice" in
    Suspend) systemctl suspend ;;
    Hibernate) systemctl hibernate ;;
    Reboot) systemctl reboot ;;
    Shutdown) systemctl poweroff ;;
esac
