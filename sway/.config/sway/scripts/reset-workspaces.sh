#!/usr/bin/env bash
set -euo pipefail
# Recomputes where every workspace belongs for whatever's connected right
# now, rather than assuming external_main is always present. Covers:
#   - laptop only                         -> everything folds onto it
#   - external_main (+ laptop)            -> 1-8 on main, 9 on laptop
#   - external_main + one extra monitor   -> as above, 10 on the extra
#   - one non-main external (+ laptop)    -> 1-8 on it, 9 on laptop
. ~/.config/sway/scripts/sway_common.sh

laptop=$(resolve_output_name "$laptop_screen")
main=$(resolve_output_name "$external_main")

# Active outputs other than the laptop panel and external_main - any
# additional monitor plugged in alongside or instead of it.
mapfile -t others < <(swaymsg -t get_outputs -r | jq -r --arg laptop "$laptop" --arg main "$main" '
    .[] | select(.active and .name != $laptop and .name != $main) | .name
')

# Workspaces 1-8 target external_main when it's connected; failing that,
# whatever other external monitor is plugged in (a random-display
# scenario); failing that, the laptop panel itself.
if [[ -n $main ]]; then
    primary=$main
elif [[ ${#others[@]} -gt 0 ]]; then
    primary=${others[0]}
    others=("${others[@]:1}")
else
    primary=$laptop
fi

# Workspace 9 (the keepassxc anchor, per its assign rule in sway/config)
# always wants the laptop panel, falling back to primary if the panel is
# off (e.g. lid closed).
anchor=${laptop:-$primary}

# One swaymsg call rather than one per workspace: sway arranges once per
# invocation, so separate calls visibly flash through every workspace on
# the way. The names interpolated here are resolved connectors (eDP-1,
# DP-2), never the space-containing descriptors, so they need no quoting.
cmd=""
for n in 1 2 3 4 5 6 7 8; do
    cmd+="workspace number $n; move workspace to output $primary; "
done
cmd+="workspace number 9; move workspace to output $anchor; "

# A genuinely extra output beyond primary/laptop (main + one more
# monitor) gets workspace 10 - e.g. presenting/a movie alongside the
# usual desk setup.
if [[ ${#others[@]} -gt 0 ]]; then
    cmd+="workspace number 10; move workspace to output ${others[0]}; "
fi

swaymsg "${cmd}workspace number 1"
