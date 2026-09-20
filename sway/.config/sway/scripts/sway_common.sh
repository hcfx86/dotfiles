#!/usr/bin/env bash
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
# The `if` (rather than `pgrep ... && exit 0`) matters under `set -e`: a
# bare `cond && action` statement whose cond is false - the common case,
# wofi not already running - itself exits non-zero and would abort the
# caller right here instead of falling through.
guard_single_wofi() {
    if pgrep -x wofi >/dev/null; then
        exit 0
    fi
}

# Scrapes a device block out of `wpctl status` into a wofi picker and sets
# the chosen device as the default. $1/$2 are the block's start/stop
# headers - status lists an Audio and a Video section, each with their own
# Sinks:/Sources: headers, so a plain range can't just run to the next
# occurrence of $1, it has to be told where to stop. $3 is the wofi width,
# $4 the prompt - see call sites for how the width is measured.
wpctl_menu() {
    local start=$1 stop=$2 width=$3 prompt=$4
    local -A id_for=()
    local -a entries=()
    local line id name selection

    while IFS= read -r line; do
        [[ $line =~ ^[^0-9]*([0-9]+)\.[[:space:]]*(.*)$ ]] || continue
        id=${BASH_REMATCH[1]}
        name=${BASH_REMATCH[2]%%\[vol:*}
        read -r name <<<"$name"
        [[ $line == *'*'* ]] && name+=" (current)"
        id_for[$name]=$id
        entries+=("$name")
    done < <(wpctl status | awk -v start="${start}:" -v stop="${stop}:" '
        $0 ~ start { started=1; next }
        started && $0 ~ stop { exit }
        started
    ')

    selection=$(printf '%s\n' "${entries[@]}" | ~/.config/sway/scripts/wofi-launcher.sh --dmenu --width="$width" --prompt "$prompt")
    [[ -n $selection && -n ${id_for[$selection]+x} ]] && wpctl set-default "${id_for[$selection]}"
}
