#!/usr/bin/env bash

# This script defines just a mode for rofi instead of being a self-contained
# executable that launches rofi by itself. This makes it more flexible than
# running rofi inside this script as now the user can call rofi as one pleases.
# For instance:
#
#   rofi -show powermenu -modi powermenu:./rofi-power-menu
#
# See README.md for more information.

set -e
set -u

# All supported choices
# Hibernate is only offered when it can work: it needs active swap on a disk (zram swap lives in
# RAM and cannot hold a hibernation image). Hiding it avoids an entry that would just fail.
has_swap() {
    awk 'NR > 1 && $1 !~ /zram/ { found = 1 } END { exit !found }' "${DWM_SWAPS_FILE:-/proc/swaps}" 2>/dev/null
}

all=(shutdown reboot lockscreen suspend)
has_swap && all+=(hibernate)
all+=(logout)

# By default, show all (i.e., just copy the array)
show=("${all[@]}")

declare -A texts
texts[lockscreen]="lock"
texts[switchuser]="switch user"
texts[logout]="log out"
texts[suspend]="suspend"
texts[hibernate]="hibernate"
texts[reboot]="reboot"
texts[shutdown]="shut down"

declare -A icons
icons[lockscreen]=$'\Uf033e'
icons[switchuser]=$'\Uf0019'
icons[logout]=$'\Uf0343'
icons[suspend]=$'\Uf04b2'
icons[hibernate]=$'\Uf02ca'
icons[reboot]=$'\Uf0709'
icons[shutdown]=$'\Uf0425'
icons[cancel]=$'\Uf0156'

# Question shown above the Yes / No rows
declare -A questions
questions[lockscreen]="Lock now?"
questions[logout]="Log out now?"
questions[suspend]="Suspend now?"
questions[hibernate]="Hibernate now?"
questions[reboot]="Reboot now?"
questions[shutdown]="Power off now?"

declare -A actions
actions[lockscreen]="dwm-lock --detach"
#actions[switchuser]="???"
actions[logout]="loginctl terminate-session ${XDG_SESSION_ID-}"
actions[suspend]="systemctl suspend"
actions[hibernate]="systemctl hibernate"
actions[reboot]="systemctl reboot"
actions[shutdown]="systemctl poweroff"

# By default, ask for confirmation for actions that are irreversible
confirmations=(reboot shutdown logout)

# By default, no dry run
dryrun=false
showsymbols=true
showtext=true
symbols_font="JetBrainsMono Nerd Font Mono"

function check_valid {
    option="$1"
    shift 1
    for entry in "${@}"
    do
        if [ -z "${actions[$entry]+x}" ]
        then
            echo "Invalid choice in $1: $entry" >&2
            exit 1
        fi
    done
}

# Parse command-line options
parsed=$(getopt --options=h --longoptions=help,dry-run,confirm:,choices:,choose:,symbols,no-symbols,text,no-text,symbols-font: --name "$0" -- "$@")
if [ $? -ne 0 ]; then
    echo 'Terminating...' >&2
    exit 1
fi
eval set -- "$parsed"
unset parsed
while true; do
    case "$1" in
        "-h"|"--help")
            echo "rofi-power-menu - a power menu mode for Rofi"
            echo
            echo "Usage: rofi-power-menu [--choices CHOICES] [--confirm CHOICES]"
            echo "                       [--choose CHOICE] [--dry-run] [--symbols|--no-symbols]"
            echo
            echo "Use with Rofi in script mode. For instance, to ask for shutdown or reboot:"
            echo
            echo "  rofi -show menu -modi \"menu:rofi-power-menu --choices=shutdown/reboot\""
            echo
            echo "Available options:"
            echo "  --dry-run            Don't perform the selected action but print it to stderr."
            echo "  --choices CHOICES    Show only the selected choices in the given order. Use /"
            echo "                       as the separator. Available choices are lockscreen,"
            echo "                       logout,suspend, hibernate, reboot and shutdown. By"
            echo "                       default, all available choices are shown."
            echo "  --confirm CHOICES    Require confirmation for the gives choices only. Use / as"
            echo "                       the separator. Available choices are lockscreen, logout,"
            echo "                       suspend, hibernate, reboot and shutdown. By default, only"
            echo "                       irreversible actions logout, reboot and shutdown require"
            echo "                       confirmation."
            echo "  --choose CHOICE      Preselect the given choice and only ask for a"
            echo "                       confirmation (if confirmation is set to be requested). It"
            echo "                       is strongly recommended to combine this option with"
            echo "                       --confirm=CHOICE if the choice wouldn't require"
            echo "                       confirmation by default. Available choices are"
            echo "                       lockscreen, logout, suspend, hibernate, reboot and"
            echo "                       shutdown."
            echo "  --[no-]symbols       Show Unicode symbols or not. Requires a font with support"
            echo "                       for the symbols. Use, for instance, fonts from the"
            echo "                       Nerdfonts collection. By default, they are shown"
            echo "  --[no-]text          Show text description or not."
            echo "  --symbols-font FONT  Use the given font for symbols. By default, the symbols"
            echo "                       use the same font as the text. That font is configured"
            echo "                       with rofi."
            echo "  -h,--help            Show this help text."
            exit 0
            ;;
        "--dry-run")
            dryrun=true
            shift 1
            ;;
        "--confirm")
            IFS='/' read -ra confirmations <<< "$2"
            check_valid "$1" "${confirmations[@]}"
            shift 2
            ;;
        "--choices")
            IFS='/' read -ra show <<< "$2"
            check_valid "$1" "${show[@]}"
            shift 2
            ;;
        "--choose")
            # Check that the choice is valid
            check_valid "$1" "$2"
            selectionID="$2"
            shift 2
            ;;
        "--symbols")
            showsymbols=true
            shift 1
            ;;
        "--no-symbols")
            showsymbols=false
            shift 1
            ;;
        "--text")
            showtext=true
            shift 1
            ;;
        "--no-text")
            showtext=false
            shift 1
            ;;
        "--symbols-font")
            symbols_font="$2"
            shift 2
            ;;
        "--")
            shift
            break
            ;;
        *)
            echo "Internal error" >&2
            exit 1
            ;;
    esac
done

if [ "$showsymbols" = "false" -a "$showtext" = "false" ]
then
    echo "Invalid options: cannot have --no-symbols and --no-text enabled at the same time." >&2
    exit 1
fi

# Define the messages after parsing the CLI options so that it is possible to
# configure them in the future.

function write_message {
    if [ -z ${symbols_font+x} ];
    then
        icon="<span font_size=\"medium\">$1</span>"
    else
        icon="<span font=\"${symbols_font}\" font_size=\"medium\">$1</span>"
    fi
    text="<span font_size=\"medium\">$2</span>"
    if [ "$showsymbols" = "true" ]
    then
        if [ "$showtext" = "true" ]
        then
            printf '\u200e%s \u2068%s\u2069' "$icon" "$text"
        else
            printf '\u200e%s' "$icon"
        fi
    else
        printf '%s' "$text"
    fi
}

function print_selection {
    echo -e "$1" | $(read -r -d '' entry; echo "echo $entry")
}

declare -A messages
declare -A confirmationMessages
for entry in "${all[@]}"
do
    messages[$entry]=$(write_message "${icons[$entry]}" "${texts[$entry]^}")
done
for entry in "${all[@]}"
do
    # Add zero-width space character (\u200b) to icon to ensure confirmation-
    # and regular messages never collide.
    confirmationMessages[$entry]=$(write_message "${icons[$entry]}\u200b" "Yes")
done
confirmationMessages[cancel]=$(write_message "${icons[cancel]}" "No")

function run_action {
    if [ $dryrun = true ]
    then
        # Tell what would have been done
        echo "Selected: $1" >&2
    else
        # Perform the action
        ${actions[$1]}
    fi
}

# Every "Yes" row looks the same, so the confirmation rows say what they are
# through rofi's hidden "info" field instead of through their text.
case "${ROFI_INFO-}" in
    cancel) exit 0 ;;
    yes:*)  run_action "${ROFI_INFO#yes:}"; exit 0 ;;
esac

if [ $# -gt 0 ]
then
    # If arguments given, use those as the selection
    selection="${@}"
else
    # Otherwise, use the CLI passed choice if given
    if [ -n "${selectionID+x}" ]
    then
        selection="${messages[$selectionID]}"
    fi
fi

# If not invoked by rofi, launch rofi with this script as the mode handler
if [ -z "${ROFI_RETV+x}" ]; then
    # Keep the power menu compact, but give its longest label ("Shut down")
    # enough room.  gnomio.rasi is designed for the much wider app launcher,
    # so explicitly override its large window/mainbox/element padding here.
    # The palette is still inherited from the currently selected Rofi theme.
    up=$(awk '{ s = int($1); d = int(s / 86400); h = int(s % 86400 / 3600); m = int(s % 3600 / 60)
                printf "Uptime %s%s%dm", (d ? d "d " : ""), (d || h ? h "h " : ""), m }' /proc/uptime)
    theme_override=$(cat <<EOF
window {
    location: center;
    anchor: center;
    width: 200px;
    margin: 0;
    padding: 0;
    border: 2px;
    border-color: @accent;
    border-radius: 14px;
}
mainbox {
    margin: 0;
    padding: 8px;
    spacing: 4px;
    children: [message, listview, textbox-uptime];
}
message {
    padding: 8px 10px;
    background-color: transparent;
}
textbox {
    horizontal-align: 0.5;
    text-color: @fg0;
}
textbox-uptime {
    expand: false;
    content: "$up";
    margin: 6px 10px 0 10px;
    padding: 8px 0 2px 0;
    border: 1px 0 0 0;
    border-color: @bg1;
    horizontal-align: 0.5;
    text-color: @fg1;
}
listview {
    margin: 0;
    padding: 0;
    spacing: 3px;
    columns: 1;
    lines: ${#show[@]};
    fixed-height: true;
    scrollbar: false;
}
element {
    padding: 7px 10px;
    border-radius: 8px;
}
element selected {
    background-color: @accent-trans;
    border-radius: 8px;
}
element-icon {
    size: 18px;
    padding: 0 8px 0 0;
}
element-text {
    expand: true;
    vertical-align: 0.5;
}
inputbar {
    enabled: false;
}
EOF
)
    exec rofi -show powermenu -modi "powermenu:$0" \
        -config "$HOME/.config/rofi/config.rasi" \
        -theme-str "$theme_override"
fi

# Don't allow custom entries
echo -e "\0no-custom\x1ftrue"
# Use markup
echo -e "\0markup-rows\x1ftrue"

if [ -z "${selection+x}" ]
then
    echo -e "\0prompt\x1fPower menu"
    for entry in "${show[@]}"
    do
        echo -e "${messages[$entry]}\0icon\x1f${icons[$entry]}"
    done
else
    for entry in "${show[@]}"
    do
        if [ "$selection" = "$(print_selection "${messages[$entry]}")" ]
        then
            # Check if the selected entry is listed in confirmation requirements
            for confirmation in "${confirmations[@]}"
            do
                if [ "$entry" = "$confirmation" ]
                then
                    # Ask for confirmation
                    echo -e "\0message\x1f${questions[$entry]}"
                    echo -e "${confirmationMessages[$entry]}\0icon\x1f${icons[$entry]}\x1finfo\x1fyes:$entry"
                    echo -e "${confirmationMessages[cancel]}\0icon\x1f${icons[cancel]}\x1finfo\x1fcancel"
                    exit 0
                fi
            done
            # If not, then no confirmation is required, so mark confirmed
            selection=$(print_selection "${confirmationMessages[$entry]}")
        fi
        if [ "$selection" = "$(print_selection "${confirmationMessages[$entry]}")" ]
        then
            run_action "$entry"
            exit 0
        fi
        if [ "$selection" = "$(print_selection "${confirmationMessages[cancel]}")" ]
        then
            # Do nothing
            exit 0
        fi
    done
    # The selection didn't match anything, so raise an error
    echo "Invalid selection: $selection" >&2
    exit 1
fi
