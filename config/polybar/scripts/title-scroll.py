#!/usr/bin/env python3
"""Active window title for polybar. Titles longer than WIDTH characters scroll slowly
to the end (pausing at both ends); shorter ones are shown as they are."""
import subprocess, sys, time

WIDTH = 40        # characters shown
STEP = 0.4        # seconds per character while scrolling
PAUSE = 2.5       # seconds to rest at the start and at the end

def title():
    try:
        t = subprocess.run(["xdotool", "getactivewindow", "getwindowname"], capture_output=True, text=True, timeout=2).stdout.strip()
    except (OSError, subprocess.TimeoutExpired):
        t = ""
    return (t or "Desktop").replace("%{", "% {")   # polybar would read %{...} as a format tag

def main():
    last, pos, hold = None, 0, 0.0
    while True:
        t = title()
        if t != last:
            last, pos, hold = t, 0, PAUSE
        if len(t) <= WIDTH:
            out = t
        else:
            out = t[pos:pos + WIDTH]
            if hold > 0:
                hold -= STEP
            elif pos < len(t) - WIDTH:
                pos += 1
            else:                       # reached the end: rest, then start over
                last_hold = PAUSE
                print(out, flush=True); time.sleep(last_hold); last, pos, hold = None, 0, 0.0
                continue
        print(out, flush=True)
        time.sleep(STEP)

if __name__ == "__main__":
    try:
        main()
    except (BrokenPipeError, KeyboardInterrupt):
        sys.exit(0)
