#!/usr/bin/env bash
# Waybar custom module: shows the tiling layout of the currently focused
# container (split/stacked/tabbed/floating). Follows waybar's continuous
# custom-module protocol: emit a JSON line now, then again on every
# window/workspace change.
#
# Deliberately no `set -e`: this loop has to keep running for waybar's
# lifetime, so a transient swaymsg/jq hiccup should skip an update rather
# than kill the module until waybar is restarted.
. ~/.config/sway/scripts/sway_common.sh

declare -A layout_icons=(
    [split]=' [spl] '
    [stacked]=' [stk] '
    [tabbed]=' [tab] '
    [floating]=' [flt] '
)

emit() {
    local layout
    layout=$(current_layout)

    # Nothing meaningful to show for an empty workspace, and the icon lookup
    # below would fail on it.
    case "$layout" in
        none | empty) return ;;
    esac

    printf '{"text":"%s","class":"%s","tooltip":"Layout: %s"}\n' "${layout_icons[$layout]}" "$layout" "$layout"
}

emit
# tick: sway has no layout-change event, so sway-layout-apply.sh sends one
# after changing the layout (see there).
swaymsg -t subscribe -m '["window","workspace","tick"]' | while read -r _; do
    emit
done
