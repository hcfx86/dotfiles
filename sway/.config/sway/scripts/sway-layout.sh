#!/bin/sh
# Waybar custom module: shows the tiling layout of the currently focused
# container (split/stacked/tabbed/floating). Follows waybar's continuous
# custom-module protocol: emit a JSON line now, then again on every
# window/workspace change.

icon_for() {
    case "$1" in
        splith)   printf '⬌' ;;
        splitv)   printf '⬍' ;;
        stacked)  printf '☰' ;;
        tabbed)   printf '⧉' ;;
        floating) printf '⬚' ;;
    esac
}

emit() {
    # Walk the tree looking for the focused node. A container with children
    # reports its own layout; a focused leaf (a window) has no layout of its
    # own, so its immediate parent's layout is what applies to it - that
    # "leaf" marker gets swapped for $node.layout one level up.
    layout=$(swaymsg -t get_tree -r | jq -r '
        def resolve_focus:
            . as $node
            | if $node.focused == true then
                if (($node.nodes // []) | length) > 0 then $node.layout
                elif $node.type == "floating_con" then "floating"
                elif $node.type == "workspace" then "empty"
                else "leaf"
                end
              else
                (($node.nodes // []) + ($node.floating_nodes // []))
                | map(resolve_focus) | map(select(. != null)) | first
                | if . == "leaf" then $node.layout else . end
              end;
        resolve_focus // "none"
    ')

    case "$layout" in
        none|empty) return ;;
    esac

    printf '{"text":"%s","class":"%s","tooltip":"Layout: %s"}\n' "$(icon_for "$layout")" "$layout" "$layout"
}

emit
swaymsg -t subscribe -m '["window","workspace"]' | while read -r _; do
    emit
done
