#!/usr/bin/env bash
set -uo pipefail
# Replaces sway's `output * bg`, which kills the old swaybg before the new one
# has drawn (a black flash while the full-size image decodes). A newer swaybg
# surface stacks above an older one, so here the swap is gapless.
# The small image paints almost immediately; the full-size one is brought in
# once the rest of the autostart has settled, then the small one is dropped.
low=~/.wallpapers/building-1920.jpg
full=~/.wallpapers/building.jpg

swaybg -i "$low" -m fill &
low_pid=$!

sleep 3
swaybg -i "$full" -m fill &
sleep 1
kill "$low_pid"
