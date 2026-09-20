#!/usr/bin/env bash
set -uo pipefail
# waybar's bluetooth module on-click: open blueman-manager, or close it if
# it's already open. blueman-manager's comm name is "blueman-manager"
# (fits Linux's 15-char limit) - pgrep/pkill -x won't also match the
# separate blueman-applet/blueman-tray processes.
if pgrep -x blueman-manager >/dev/null; then
    pkill -x blueman-manager
else
    exec blueman-manager
fi
