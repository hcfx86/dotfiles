#!/usr/bin/env python3
# wofi has no "size to content" option (width is always an explicit px/percent,
# see `man 5 wofi`), so measure the widest menu line with Pango ourselves and
# hand the result to `wofi --width`. Menu lines come from stdin, one per line.
import json
import subprocess
import sys

import gi

gi.require_version("Gtk", "3.0")
gi.require_version("Pango", "1.0")
from gi.repository import Gtk, Pango

FONT = "Roboto 15"  # keep in sync with wofi/.config/wofi/style.css
CHROME_PADDING = 70  # window border + outer-box/inner-box/entry margins
MIN_WIDTH = 220
MAX_SCREEN_FRACTION = 0.66


def focused_output_width(default=1920):
    try:
        outputs = json.loads(
            subprocess.check_output(["swaymsg", "-t", "get_outputs", "-r"])
        )
    except (subprocess.CalledProcessError, FileNotFoundError, json.JSONDecodeError):
        return default
    for output in outputs:
        if output.get("focused"):
            return output["rect"]["width"]
    return outputs[0]["rect"]["width"] if outputs else default


def widest_line_px(lines):
    label = Gtk.Label()
    context = label.get_pango_context()
    context.set_font_description(Pango.FontDescription(FONT))
    layout = Pango.Layout(context)
    widest = 0
    for line in lines:
        layout.set_text(line, -1)
        width, _ = layout.get_pixel_size()
        widest = max(widest, width)
    return widest


def main():
    lines = [line for line in sys.stdin.read().splitlines() if line]
    width = widest_line_px(lines) + CHROME_PADDING
    width = max(width, MIN_WIDTH)
    cap = int(focused_output_width() * MAX_SCREEN_FRACTION)
    width = min(width, cap)
    print(width)


if __name__ == "__main__":
    main()
