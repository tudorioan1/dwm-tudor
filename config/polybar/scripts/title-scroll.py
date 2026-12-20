#!/usr/bin/env python3
"""Show the focused window title in Polybar.

Titles up to WIDTH characters are shown unchanged. Longer titles scroll one
character at a time: an ellipsis marks hidden text and disappears once the
remaining tail (including the final character) fits in the display.
"""
import subprocess
import sys
import time

WIDTH = 40       # maximum displayed characters
STEP = 0.3       # seconds between scroll steps
PAUSE = 2.5      # pause at the beginning and end
ELLIPSIS = "..."


def title():
    try:
        result = subprocess.run(
            ["xdotool", "getactivewindow", "getwindowname"],
            capture_output=True,
            text=True,
            timeout=2,
            check=False,
        )
        value = result.stdout.strip()
    except (OSError, subprocess.TimeoutExpired):
        value = ""

    # Prevent a window title from being interpreted as Polybar formatting.
    return (value or "Desktop").replace("%{", "% {")


def visible_title(value, position):
    remaining = value[position:]
    if len(remaining) > WIDTH:
        return remaining[: WIDTH - len(ELLIPSIS)] + ELLIPSIS
    return remaining


def main():
    last_title = None
    position = 0
    hold = 0.0

    while True:
        current_title = title()
        if current_title != last_title:
            last_title = current_title
            position = 0
            hold = PAUSE

        if len(current_title) <= WIDTH:
            output = current_title
        else:
            output = visible_title(current_title, position)
            final_position = len(current_title) - WIDTH

            if hold > 0:
                hold = max(0.0, hold - STEP)
            elif position < final_position:
                position += 1
            else:
                # The complete final WIDTH characters are visible, including
                # the title's last character. Pause before restarting.
                print(output, flush=True)
                time.sleep(PAUSE)
                last_title = None
                position = 0
                hold = 0.0
                continue

        print(output, flush=True)
        time.sleep(STEP)


if __name__ == "__main__":
    try:
        main()
    except (BrokenPipeError, KeyboardInterrupt):
        sys.exit(0)
