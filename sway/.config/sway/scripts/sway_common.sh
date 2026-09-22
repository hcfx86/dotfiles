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

# One wofi menu at a time: taken by wofi-launcher.sh, held while a menu is
# up. A lock rather than looking for a running wofi process, because a tap
# spends 100ms+ in swayr startup before wofi exists - far longer than the
# ~33ms key-repeat interval, so several taps would each look, see nothing,
# and all open a menu.
wofi_lock="${XDG_RUNTIME_DIR:-/tmp}/wofi-launcher.lock"

# True when no menu is up, for callers reaching wofi through swayr - which
# the lock alone can't cover. swayrd serves one command at a time, so a tap
# arriving while a menu is open waits there and opens a fresh menu the
# moment that one closes, by which point the lock is genuinely free.
# Testing here drops the tap before it ever reaches swayrd. Takes and
# releases the lock, leaving wofi-launcher.sh to take it for real.
wofi_menu_idle() {
    flock -n "$wofi_lock" -c true 2>/dev/null
}

# Keep in sync with sway/config's $gaps_inner/$gaps_outer. Hardcoded rather
# than read back: sway's IPC doesn't report gaps, and the gaps command takes
# only literal amounts.
gaps_inner=6
gaps_outer=3

# The layout applying to the focused node: split, stacked, tabbed, floating,
# empty or none. A container with children reports its own layout; a focused
# leaf has none of its own, so what applies is its parent's - found as the
# node holding the focused one as a child. splith/splitv collapse to "split"
# since auto_tile picks between them by aspect ratio, making the distinction
# not a user choice. `// null` because first() over no matches yields
# nothing at all rather than null.
current_layout() {
    swaymsg -t get_tree -r | jq -r '
        def desc: recurse(.nodes[]?, .floating_nodes[]?);
        (first(desc | select(.focused)) // null) as $f
        | if $f == null then "none"
          elif $f.type == "workspace" then "empty"
          elif $f.type == "floating_con" then "floating"
          elif ($f.nodes | length) > 0 then $f.layout
          else first(desc | select([.nodes[]?, .floating_nodes[]?] | any(.focused))).layout
          end
        | if . == "splith" or . == "splitv" then "split" else . end
    '
}

# Resolves a connector name (eDP-1) or "make model serial" descriptor down
# to the connector name currently in use, or nothing if no *active* output
# matches - get_outputs lists connected outputs even when disabled (e.g.
# via `output X disable`), so this also filters those out.
resolve_output_name() {
    swaymsg -t get_outputs -r | jq -r --arg target "$1" '
        .[] | select((.name == $target or "\(.make) \(.model) \(.serial)" == $target) and .active) | .name
    ' | head -n1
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
    [[ -n $selection && -v id_for[$selection] ]] && wpctl set-default "${id_for[$selection]}"
}
