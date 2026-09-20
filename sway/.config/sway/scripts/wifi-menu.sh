#!/bin/sh
. ~/.config/sway/scripts/sway_common.sh
guard_single_wofi

# nmcli has no built-in picker, so scrape `dev wifi list` into a wofi dmenu.
# A cold scan can take a few seconds, so width is a fixed worst-case bound
# (32 chars - the max SSID length 802.11 allows - plus " (secured)")
# instead of being measured off the real list - that way wofi launches
# immediately, piped straight from nmcli/awk, instead of waiting on nmcli
# before it can even appear. 704px fits that bound in wofi's Roboto 15
# font (wofi/style.css) with room for the window chrome; remeasure if you
# change that font.
selection=$(nmcli -t -f active,ssid,security dev wifi list | awk -F: '
    !seen[$2]++ && $2 != "" {
        line = $2
        if ($1 == "yes") line = line " (connected)"
        else if ($3 != "") line = line " (secured)"
        print line
    }
' | ~/.config/sway/scripts/wofi-launcher.sh --dmenu --width=704 --prompt "Wi-Fi")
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
