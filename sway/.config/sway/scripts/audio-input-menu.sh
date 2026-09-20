#!/bin/sh
# See wifi-menu.sh for why this guard exists: prevents repeat clicks during
# wofi's startup window from piling up multiple instances.
pgrep -x wofi >/dev/null && exit 0

# wpctl has no "list sources" command, so scrape the Sources: block from `wpctl status`.
# Audio and Video sections each have their own Sources:/Filters: headers, and a
# plain sed range restarts on every match — stop after the first block so the
# Video section's sources (e.g. a webcam) can't leak into the menu.
status=$(wpctl status)
sources=$(printf '%s\n' "$status" | awk '
    /Sources:/ && !started { started=1; next }
    started && /Filters:/ { exit }
    started { print }
' | grep -E '[0-9]+\.')

menu=$(printf '%s\n' "$sources" | while IFS= read -r line; do
    id=$(printf '%s' "$line" | grep -oE '[0-9]+\.' | head -1 | tr -d '.')
    name=$(printf '%s' "$line" | sed -E 's/^[^0-9]*[0-9]+\.[[:space:]]*//; s/[[:space:]]*\[vol:.*//; s/[[:space:]]*$//')
    if printf '%s' "$line" | grep -q '\*'; then
        name="$name (current)"
    fi
    printf '%s\t%s\n' "$name" "$id"
done)

labels=$(printf '%s\n' "$menu" | cut -f1)
width=$(printf '%s\n' "$labels" | ~/.config/sway/scripts/wofi-width.py)
selection=$(printf '%s\n' "$labels" | ~/.config/sway/scripts/wofi-launcher.sh --dmenu --width="$width" --prompt "Audio Input")
[ -z "$selection" ] && exit 0

id=$(printf '%s\n' "$menu" | awk -F'\t' -v sel="$selection" '$1 == sel {print $2}')
[ -n "$id" ] && wpctl set-default "$id"
