#!/usr/bin/env bash
set -uo pipefail
# keepassxc's assign rule puts it on workspace 9, which lives on the laptop
# screen, and no_focus is ignored for a workspace's first window. Keep focus
# on workspace 1 both before it launches and once its window has mapped.
app_id="org.keepassxc.KeePassXC"

swaymsg workspace number 1 >/dev/null
keepassxc &

if timeout 30 swaymsg -t subscribe -m '["window"]' \
    | jq -n --unbuffered -e --arg id "$app_id" \
        'first(inputs | select(.change == "new" and .container.app_id == $id)) | true' >/dev/null; then
    swaymsg workspace number 1 >/dev/null
fi
