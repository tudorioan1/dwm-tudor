#!/bin/bash

# Colours follow the active theme: they are read from polybar's generated colors.ini
# (written by theme-apply.sh), so they work on light and dark themes alike. Setting
# DWM_TAG_*_COLOR in dwm-tags.ini still overrides them.
PB_COLORS_FILE="${XDG_CONFIG_HOME:-$HOME/.config}/polybar/themes/minimal/colors.ini"
pb_color() {   # pb_color <key> <fallback>
    local v
    v="$(sed -n "s/^$1[[:space:]]*=[[:space:]]*\(#[0-9A-Fa-f]\{6\}\).*/\1/p" "$PB_COLORS_FILE" 2>/dev/null | head -n1)"
    printf '%s' "${v:-$2}"
}
COLOR_ACTIVE="${DWM_TAG_ACTIVE_COLOR:-$(pb_color blue '#eceff4')}"        # accent
COLOR_ACTIVE_TEXT="$(pb_color fg '#d8dee9')"                            # text inside highlighted active tag
COLOR_BG_ALT="$(pb_color bg-alt '#3b4252')"                              # active tag background
COLOR_OCCUPIED="${DWM_TAG_OCCUPIED_COLOR:-$(pb_color tag-occupied "$(pb_color fg '#d8dee9')")}"   # between fg-alt and fg
COLOR_URGENT="${DWM_TAG_URGENT_COLOR:-$(pb_color red '#bf616a')}"         # red
COLOR_EMPTY="${DWM_TAG_EMPTY_COLOR:-$(pb_color tag-empty "$(pb_color fg-alt '#4c566a')")}"       # between bg and fg-alt
FONT_ACTIVE="${DWM_TAG_ACTIVE_FONT:-2}"              # Font index for active
FONT_OCCUPIED="${DWM_TAG_OCCUPIED_FONT:-4}"          # Font index for occupied
FONT_URGENT="${DWM_TAG_URGENT_FONT:-3}"              # Font index for urgent
FONT_EMPTY="${DWM_TAG_EMPTY_FONT:-1}"                # Font index for empty (normal weight)
NUM_TAGS="${DWM_TAG_COUNT:-9}"                       # Always show this many tags
ROMAN_TAGS=(I II III IV V VI VII VIII IX)             # Roman labels for DWM tags 1..9

# Appearance -> Workspace Tags controls this preference. The project default is
# the original compact style; "highlighted" adds the active-tag background/pill.
CFG_DIR="${XDG_CONFIG_HOME:-$HOME/.config}"
TAG_STYLE_FILE="$CFG_DIR/dwm-tudor/tag-style"
TAG_STYLE="${DWM_TAG_STYLE:-$(cat "$TAG_STYLE_FILE" 2>/dev/null || printf classic)}"
case "$TAG_STYLE" in highlighted|classic) ;; *) TAG_STYLE=classic ;; esac

# Function to generate and output the tag display
update_tags() {

# Get all client windows from EWMH (much faster than xdotool)
declare -A occupied_tags
declare -A urgent_tags
client_list=$(xprop -root _NET_CLIENT_LIST 2>/dev/null | cut -d'#' -f2)

if [ -n "$client_list" ]; then
    # Parse window IDs and query their desktops
    for win_id in $(echo "$client_list" | tr ',' '\n' | tr -d ' '); do
        if [ -n "$win_id" ]; then
            desktop=$(xprop -id "$win_id" _NET_WM_DESKTOP 2>/dev/null | awk '{print $3}')
            # Skip if not set or is 4294967295 (sticky/all desktops)
            if [ -n "$desktop" ] && [ "$desktop" != "4294967295" ]; then
                occupied_tags[$desktop]=1

                # Check for urgent hint
                hints=$(xprop -id "$win_id" WM_HINTS 2>/dev/null)
                if echo "$hints" | command grep -q "urgency hint"; then
                    urgent_tags[$desktop]=1
                fi
            fi
        fi
    done
fi

    # Get current desktop from all monitors
    current=$(xprop -root _NET_CURRENT_DESKTOP 2>/dev/null | awk '{print $3}')
    current=${current:-0}

    # Output tags 1..NUM_TAGS - always show all of them, occupied or not
    output=""
    for ((i=0; i<NUM_TAGS; i++)); do
        tag=$((i + 1))
        roman_tag="${ROMAN_TAGS[$i]:-$tag}"
        # Polybar action tags make every workspace clickable. DWM handles the
        # EWMH _NET_CURRENT_DESKTOP request and switches the selected monitor
        # to the matching tag (desktop indices are zero-based).
        click_open="%{A1:xdotool set_desktop ${i}:}"
        click_close="%{A}"

        if [ "$i" = "$current" ]; then
            if [ "$TAG_STYLE" = "highlighted" ]; then
                # Alternate style: subtle active background and accent underline.
                output+="${click_open}%{B${COLOR_BG_ALT}}%{u${COLOR_ACTIVE}}%{+u} %{F${COLOR_ACTIVE_TEXT}}%{T${FONT_ACTIVE}}$roman_tag%{T-}%{F-} %{-u}%{B-}${click_close} "
            else
                # Original project style: accent-colored numeral, no background.
                output+="${click_open}%{F${COLOR_ACTIVE}}%{T${FONT_ACTIVE}}$roman_tag%{T-}%{F-}${click_close} "
            fi
        elif [ "${urgent_tags[$i]}" = "1" ]; then
            # Urgent tag (has urgent window)
            output+="${click_open}%{F${COLOR_URGENT}}%{T${FONT_URGENT}}$roman_tag%{T-}%{F-}${click_close} "
        elif [ "${occupied_tags[$i]}" = "1" ]; then
            # Occupied tag (has windows)
            output+="${click_open}%{F${COLOR_OCCUPIED}}%{T${FONT_OCCUPIED}}$roman_tag%{T-}%{F-}${click_close} "
        else
            # Empty tag (no windows, still shown but dimmed)
            output+="${click_open}%{F${COLOR_EMPTY}}%{T${FONT_EMPTY}}$roman_tag%{T-}%{F-}${click_close} "
        fi
    done

    echo "${output% }"
}

# Check if tail mode is enabled (for event-driven updates)
if [ "$1" = "--tail" ]; then
    # Output initial state
    update_tags

    # Listen for property changes that indicate desktop/tag changes
    # Monitors: DWM_TAG_UPDATE (custom signal), _NET_CURRENT_DESKTOP (active desktop),
    # and _NET_CLIENT_LIST (window list changes)
    xprop -root -spy DWM_TAG_UPDATE _NET_CURRENT_DESKTOP _NET_CLIENT_LIST 2>/dev/null | \
    while read -r line; do
        update_tags
    done
else
    # Legacy polling mode - just run once
    update_tags
fi
