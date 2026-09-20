#!/bin/sh
# Themed replacement for waybar's built-in GTK popover menu (menu-file/menu-actions),
# which ignores style.css and can't be made to match the bar.
# See wifi-menu.sh for why this guard exists: prevents repeat clicks during
# wofi's startup window from piling up multiple instances.
pgrep -x wofi >/dev/null && exit 0

options='Suspend
Hibernate
Reboot
Shutdown'
width=$(printf '%s\n' "$options" | ~/.config/sway/scripts/wofi-width.py)
choice=$(printf '%s\n' "$options" | ~/.config/sway/scripts/wofi-launcher.sh --dmenu --width="$width" --lines=4 --prompt "Power")

case "$choice" in
    Suspend) systemctl suspend ;;
    Hibernate) systemctl hibernate ;;
    Reboot) reboot ;;
    Shutdown) shutdown ;;
esac
