#!/usr/bin/env bash

THEME="minimal"

# Replace only this DWM session's bars. Never kill Polybar instances owned by
# another desktop session of the same user (for example XFCE).
if [[ -n "${DWM_AUTOSTART_PGID:-}" ]]; then
    if pgrep -g "$DWM_AUTOSTART_PGID" -x polybar >/dev/null 2>&1; then
        pkill -g "$DWM_AUTOSTART_PGID" -x polybar 2>/dev/null || true
        while pgrep -g "$DWM_AUTOSTART_PGID" -x polybar >/dev/null 2>&1; do sleep 0.2; done
    fi
elif pgrep -u "$UID" -x polybar >/dev/null 2>&1; then
    # Outside DWM, leave another desktop's Polybar untouched.
    exit 0
fi

# Determine config path: prefer ~/.config/polybar (installed), fallback to repo location
SCRIPT_DIR="$(cd "$(dirname "$0")" && pwd)"
if [ -f "$HOME/.config/polybar/themes/$THEME/config.ini" ]; then
    CONFIG_DIR="$HOME/.config/polybar"
elif [ -f "$SCRIPT_DIR/themes/$THEME/config.ini" ]; then
    CONFIG_DIR="$SCRIPT_DIR"
else
    CONFIG_DIR="$HOME/.config/polybar"
fi

CONFIG_FILE="$CONFIG_DIR/themes/$THEME/config.ini"
LAPTOP_CONFIG_FILE="$CONFIG_DIR/themes/$THEME/laptop-config.ini"

if command ls /sys/class/power_supply/ 2>/dev/null | command grep -q '^BAT'; then
	CONFIG_FILE=$LAPTOP_CONFIG_FILE
	# Detect battery and adapter names for polybar battery module
	export DWM_BATTERY=$(command ls /sys/class/power_supply/ 2>/dev/null | command grep -E '^BAT[0-9]' | head -1)
	export DWM_ADAPTER=$(command ls /sys/class/power_supply/ 2>/dev/null | command grep -Ev '^BAT' | head -1)
fi

# Apply Control Center -> Appearance -> Bar Widgets preferences to a runtime
# copy of the selected config. Clock seconds are handled independently from
# the chosen date/time format, so they work with every Clock Format preset.
HIDDEN="${XDG_CONFIG_HOME:-$HOME/.config}/dwm-tudor/bar-hidden"
BAR_POSITION_FILE="${XDG_CONFIG_HOME:-$HOME/.config}/dwm-tudor/bar-position"
BAR_POSITION="$(cat "$BAR_POSITION_FILE" 2>/dev/null || true)"
BAR_BOTTOM=""
case "$BAR_POSITION" in
    top)    BAR_BOTTOM=false ;;
    bottom) BAR_BOTTOM=true ;;
esac
FILTER=()
SHOW_SECONDS=1
if [ -s "$HIDDEN" ]; then
    while IFS= read -r item; do
        case "$item" in
            seconds) SHOW_SECONDS=0 ;;
            ?*)      FILTER+=(-e "/^modules-right = /s/ $item\\b//") ;;
        esac
    done < "$HIDDEN"
fi
OUT="${XDG_RUNTIME_DIR:-/tmp}/dwm-polybar-$UID"
mkdir -p "$OUT"
# date.ini is pulled in through include-modules.ini, so inline includes first.
# If no modules are hidden, skip sed (which otherwise expects a script on stdin).
awk -v home="$HOME" '
    function emit(f,   line, inc) {
        while ((getline line < f) > 0) {
            if (line ~ /^include-file[ \t]*=/) { inc = line; sub(/^[^=]*=[ \t]*/, "", inc); sub(/\$HOME/, home, inc); emit(inc) }
            else print line
        }
        close(f)
    }
    BEGIN { emit(ARGV[1]); exit }' "$CONFIG_FILE" |
    { if ((${#FILTER[@]})); then sed "${FILTER[@]}"; else cat; fi; } |
    awk -v show_seconds="$SHOW_SECONDS" -v bar_bottom="$BAR_BOTTOM" '
        /^[ \t]*bottom[ \t]*=/ { if (bar_bottom != "") sub(/=.*/, "= " bar_bottom) }
        /^time(-alt)?[ \t]*=/ {
            if (show_seconds) {
                # Add seconds after minutes for 24-hour and 12-hour formats.
                if ($0 !~ /%S/) sub(/%M/, "%M:%S")
            } else {
                # Keep the selected format but omit seconds when the widget is off.
                gsub(/:%S/, "")
            }
        }
        { print }
    ' > "$OUT/config.ini"
CONFIG_FILE="$OUT/config.ini"

# Check if xrandr is available and get monitor list
if command -v xrandr > /dev/null 2>&1; then
    # Get list of connected monitors
    mapfile -t MONITORS < <(xrandr --query | command grep " connected" | cut -d" " -f1)
    MONITOR_COUNT=${#MONITORS[@]}
    
    # Detect primary monitor
    PRIMARY_MONITOR=$(xrandr --query | command grep " connected primary" | cut -d" " -f1)
    
    # If no primary monitor is explicitly set, use the first one
    if [ -z "$PRIMARY_MONITOR" ]; then
        PRIMARY_MONITOR=${MONITORS[0]}
        echo "No primary monitor detected, using first monitor: $PRIMARY_MONITOR"
    else
        echo "Primary monitor detected: $PRIMARY_MONITOR"
    fi
    
    echo "Detected $MONITOR_COUNT monitors: ${MONITORS[*]}"
    
    if [ $MONITOR_COUNT -eq 1 ]; then
        # Single monitor setup - launch main bar with tray and EWMH
        echo "Single monitor setup - launching main polybar with tray and EWMH on ${MONITORS[0]}"
        MONITOR=${MONITORS[0]} polybar main -c "$CONFIG_FILE" &
    else
        # Multi-monitor setup
        echo "Multi-monitor setup - EWMH and systray only on primary monitor"
        
        # Launch polybar on all connected monitors
        for monitor in "${MONITORS[@]}"; do
            if [ "$monitor" = "$PRIMARY_MONITOR" ]; then
                # Primary monitor gets the tray and EWMH
                MONITOR=$monitor polybar main -c "$CONFIG_FILE" &
                echo "Launched primary polybar with tray and EWMH on $monitor"
            else
                # Secondary monitors don't get the tray or EWMH
                MONITOR=$monitor polybar secondary -c "$CONFIG_FILE" &
                echo "Launched secondary polybar without tray on $monitor"
            fi
        done
    fi
else
    # Fallback: launch main bar if xrandr is not available
    echo "xrandr not available - launching fallback main polybar with tray"
    polybar main -c "$CONFIG_FILE" &
fi

# Wait for Polybar to be ready before returning.
# This ensures tray apps started after this script can find the tray owner.
if command -v xdotool >/dev/null 2>&1; then
    for i in $(seq 1 30); do
        if xdotool search --class Polybar >/dev/null 2>&1; then
            break
        fi
        sleep 0.1
    done
else
    sleep 1   # xdotool not installed - give polybar a moment instead
fi
