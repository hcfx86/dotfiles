#!/usr/bin/env bash
set -uo pipefail
# sway has no exposé-style visual overview, so this is the text equivalent:
# list open windows (grouped by workspace) in a wofi picker and focus the
# chosen one. Bound to the three-finger swipe-up gesture in sway/config.
. ~/.config/sway/scripts/sway_common.sh
guard_single_wofi

declare -A id_for=()
declare -a entries=()

# Walks the tree collecting leaf windows (a node with no children of its
# own and an app_id/window_properties). leaves() is called once per
# workspace with that workspace's name as ws, which then rides along
# unchanged through the recursion - the same "carry context down through
# recurse" shape as resolve_focus in sway-layout.sh.
while IFS=$'\t' read -r id label; do
    id_for[$label]=$id
    entries+=("$label")
done < <(swaymsg -t get_tree -r | jq -r '
    def leaves(ws):
        if ((.nodes // []) + (.floating_nodes // [])) == [] then
            if .app_id != null or .window_properties != null then
                [{id, ws: ws, app: (.app_id // .window_properties.class // "window"), name}]
            else
                []
            end
        else
            [((.nodes // []) + (.floating_nodes // []))[] | leaves(ws)] | add
        end;
    [.. | objects | select(.type == "workspace") | leaves(.name)] | add // []
    | .[] | select(.focused != true)
    | "\(.id)\t[\(.ws)] \(.app): \(.name)"
')

[[ ${#entries[@]} -eq 0 ]] && exit 0

selection=$(printf '%s\n' "${entries[@]}" | ~/.config/sway/scripts/wofi-launcher.sh --dmenu --width=45% --prompt "Windows")
[[ -n $selection && -v id_for[$selection] ]] && swaymsg "[con_id=${id_for[$selection]}] focus"
