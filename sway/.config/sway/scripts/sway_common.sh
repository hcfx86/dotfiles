#!/bin/sh
# Sourced by the other scripts here, not run directly: shared values and
# functions so there's one place to update them.

# Keep in sync with sway/config's $laptop_screen/$external_main/
# $external_secondary. waybar/config.jsonc can't source this file (JSONC
# has no variable substitution) so its "output" keys and swaync-toggle.sh
# args need hand-updating too - see sway/config's "Output identifiers".
laptop_screen="eDP-1"
external_main="Dell Inc. DELL U2724DE MONITOR-SERIAL-1"
external_secondary="Dell Inc. DELL P2419HC MONITOR-SERIAL-2"

# Resolves a connector name (eDP-1) or "make model serial" descriptor down
# to the connector name currently in use, or nothing if no *active* output
# matches - get_outputs lists connected outputs even when disabled (e.g.
# via `output X disable`), so this also filters those out.
resolve_output_name() {
    swaymsg -t get_outputs -r | jq -r --arg target "$1" '
        .[] | select((.name == $target or "\(.make) \(.model) \(.serial)" == $target) and .active) | .name
    ' | head -n1
}

# wofi takes a moment to appear and waybar/sway don't debounce clicks, so
# a few impatient re-triggers would each spawn another instance to close.
guard_single_wofi() {
    pgrep -x wofi >/dev/null && exit 0
}
