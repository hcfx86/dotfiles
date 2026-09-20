#!/bin/sh
# wofi takes a moment to appear; waybar doesn't debounce on-click, so a few
# impatient re-clicks during that window would each spawn another instance
# that then all need closing. Bail out early if one's already pending.
pgrep -x wofi >/dev/null && exit 0

# nmcli has no built-in picker, so scrape `dev wifi list` into a wofi dmenu.
# A cold scan can take a few seconds, so width is sized off a placeholder
# (longest possible SSID + suffix) instead of the real list — that way wofi
# launches immediately, piped straight from nmcli/awk, and pops up empty
# before filling in rather than waiting on nmcli before it can even appear.
width=$(printf '%s\n' 'MMMMMMMMMMMMMMMMMMMMMMMMMMMMMMMM (secured)' | ~/.config/sway/scripts/wofi-width.py)

selection=$(nmcli -t -f active,ssid,security dev wifi list | awk -F: '
    !seen[$2]++ && $2 != "" {
        line = $2
        if ($1 == "yes") line = line " (connected)"
        else if ($3 != "") line = line " (secured)"
        print line
    }
' | ~/.config/sway/scripts/wofi-launcher.sh --dmenu --width="$width" --prompt "Wi-Fi")
[ -z "$selection" ] && exit 0

case "$selection" in
    *" (connected)") exit 0 ;;
esac

ssid=$(printf '%s' "$selection" | sed -E 's/ \((connected|secured)\)$//')

if nmcli -t -f NAME connection show | grep -Fxq "$ssid"; then
    nmcli connection up "$ssid" >/dev/null 2>&1
    exit $?
fi

case "$selection" in
    *" (secured)")
        password=$(~/.config/sway/scripts/wofi-launcher.sh --dmenu --password --width=25% --height=1)
        [ -z "$password" ] && exit 0
        nmcli dev wifi connect "$ssid" password "$password" >/dev/null 2>&1
        ;;
    *)
        nmcli dev wifi connect "$ssid" >/dev/null 2>&1
        ;;
esac
