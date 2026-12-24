#!/usr/bin/env bash
# Report a real CPU temperature from hwmon. Avoid generic ACPI thermal-zone 0,
# which frequently belongs to the motherboard rather than the processor.
set -u

SYS_ROOT="${DWM_SYSFS_ROOT:-/sys}"
HWMON_DIR="$SYS_ROOT/class/hwmon"
THERMAL_DIR="$SYS_ROOT/class/thermal"

valid_temp() {
    local input="$1"
    [[ "$input" =~ ^-?[0-9]+$ ]] || return 1
    # Sysfs hwmon/thermal temperatures are normally millidegrees Celsius.
    (( input >= -20000 && input <= 150000 )) || return 1
    printf '%d\n' "$((input / 1000))"
}

read_input() {
    local file="$1" raw
    [[ -r "$file" ]] || return 1
    IFS= read -r raw < "$file" || return 1
    valid_temp "$raw"
}

find_labeled_input() {
    local dir="$1" wanted="$2" label_file label input result
    for label_file in "$dir"/temp*_label; do
        [[ -r "$label_file" ]] || continue
        IFS= read -r label < "$label_file" || continue
        label="$(printf '%s' "$label" | tr '[:upper:]' '[:lower:]')"
        case "$wanted:$label" in
            package:*package*|tdie:*tdie*|tctl:*tctl*|cpu:*cpu*)
                input="${label_file%_label}_input"
                result="$(read_input "$input")" || continue
                printf '%s\n' "$result"
                return 0
                ;;
        esac
    done
    return 1
}

# Driver order matters: coretemp package, AMD die, then AMD control temperature.
for driver in coretemp k10temp zenpower cpu_thermal; do
    for hwmon in "$HWMON_DIR"/hwmon*; do
        [[ -d "$hwmon" && -r "$hwmon/name" ]] || continue
        IFS= read -r name < "$hwmon/name" || continue
        [[ "$name" == "$driver" ]] || continue

        case "$driver" in
            coretemp)
                value="$(find_labeled_input "$hwmon" package)" || value=""
                # On standard coretemp devices temp1 is Package id 0.
                [[ -n "$value" ]] || value="$(read_input "$hwmon/temp1_input")" || value=""
                ;;
            k10temp|zenpower)
                value="$(find_labeled_input "$hwmon" tdie)" || value=""
                [[ -n "$value" ]] || value="$(find_labeled_input "$hwmon" tctl)" || value=""
                # Both drivers expose the CPU temperature on temp1 when labels
                # are unavailable; do not fall back to a different hwmon driver.
                [[ -n "$value" ]] || value="$(read_input "$hwmon/temp1_input")" || value=""
                ;;
            cpu_thermal)
                value="$(read_input "$hwmon/temp1_input")" || value=""
                ;;
        esac

        if [[ -n "$value" ]]; then
            printf '%s°C\n' "$value"
            exit 0
        fi
    done
done

# A few platforms expose the CPU package only through a specifically named
# thermal zone. Generic zones (especially thermal-zone0/acpitz) are ignored.
for zone in "$THERMAL_DIR"/thermal_zone*; do
    [[ -r "$zone/type" && -r "$zone/temp" ]] || continue
    IFS= read -r zone_type < "$zone/type" || continue
    zone_type="$(printf '%s' "$zone_type" | tr '[:upper:]' '[:lower:]')"
    case "$zone_type" in
        x86_pkg_temp|cpu-thermal|cpu_thermal|cpu-thermal-*)
            value="$(read_input "$zone/temp")" || value=""
            if [[ -n "$value" ]]; then
                printf '%s°C\n' "$value"
                exit 0
            fi
            ;;
    esac
done

# Honest fallback: never present a motherboard/ACPI reading as CPU temperature.
printf 'N/A\n'
