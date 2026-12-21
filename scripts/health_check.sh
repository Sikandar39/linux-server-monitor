#!/usr/bin/env bash
# Linux Server Health Monitoring & Automation System

set -o pipefail

SCRIPT_DIR="$(cd -- "$(dirname -- "${BASH_SOURCE[0]}")" && pwd)"
PROJECT_DIR="$(cd -- "$SCRIPT_DIR/.." && pwd)"
CONFIG_FILE="$PROJECT_DIR/config/monitor.conf"
REPORT_DIR="$PROJECT_DIR/reports"
LOG_DIR="$PROJECT_DIR/logs"

required_commands=(awk date df dirname free grep head hostname mkdir ps sleep tail tee uname uptime)

for command_name in "${required_commands[@]}"; do
    if ! command -v "$command_name" >/dev/null 2>&1; then
        printf 'ERROR: Required command not found: %s\n' "$command_name" >&2
        exit 1
    fi
done

if [[ ! -r "$CONFIG_FILE" ]]; then
    printf 'ERROR: Cannot read configuration file: %s\n' "$CONFIG_FILE" >&2
    exit 1
fi

if ! source "$CONFIG_FILE"; then
    printf 'ERROR: Could not load configuration file: %s\n' "$CONFIG_FILE" >&2
    exit 1
fi

validate_threshold() {
    local setting_name="$1"
    local setting_value="$2"

    if [[ ! "$setting_value" =~ ^[0-9]+$ ]] ||
       (( setting_value < 1 || setting_value > 100 )); then
        printf 'ERROR: %s must be a whole number from 1 to 100.\n' "$setting_name" >&2
        exit 1
    fi
}

validate_threshold "DISK_WARNING_PERCENT" "$DISK_WARNING_PERCENT"
validate_threshold "MEMORY_WARNING_PERCENT" "$MEMORY_WARNING_PERCENT"

if ! mkdir -p "$REPORT_DIR" "$LOG_DIR"; then
    printf 'ERROR: Could not create the report and log directories.\n' >&2
    exit 1
fi

RUN_STAMP=$(date '+%Y%m%d_%H%M')
REPORT_TIME=$(date '+%Y-%m-%d %H:%M:%S')
REPORT_FILE="$REPORT_DIR/health_${RUN_STAMP}.txt"
LOG_FILE="$LOG_DIR/health.log"

# Save output to a timestamped report and append it to the log.
exec > >(tee "$REPORT_FILE" | tee -a "$LOG_FILE") 2>&1

get_cpu_usage_percent() {
    local cpu_label
    local cpu_user cpu_nice cpu_system cpu_idle cpu_iowait cpu_irq cpu_softirq cpu_steal cpu_guest cpu_guest_nice
    local total_before idle_before total_after idle_after total_delta idle_delta

    if ! read -r cpu_label cpu_user cpu_nice cpu_system cpu_idle cpu_iowait cpu_irq cpu_softirq cpu_steal cpu_guest cpu_guest_nice < /proc/stat; then
        return 1
    fi

    total_before=$((cpu_user + cpu_nice + cpu_system + cpu_idle + cpu_iowait + cpu_irq + cpu_softirq + cpu_steal))
    idle_before=$((cpu_idle + cpu_iowait))

    sleep 1

    if ! read -r cpu_label cpu_user cpu_nice cpu_system cpu_idle cpu_iowait cpu_irq cpu_softirq cpu_steal cpu_guest cpu_guest_nice < /proc/stat; then
        return 1
    fi

    total_after=$((cpu_user + cpu_nice + cpu_system + cpu_idle + cpu_iowait + cpu_irq + cpu_softirq + cpu_steal))
    idle_after=$((cpu_idle + cpu_iowait))
    total_delta=$((total_after - total_before))
    idle_delta=$((idle_after - idle_before))

    if (( total_delta <= 0 )); then
        return 1
    fi

    printf '%d\n' "$((100 * (total_delta - idle_delta) / total_delta))"
}

printf '=== Linux Server Health Check ===\n'
printf 'Host: %s\n' "$(hostname)"
printf 'Report time: %s\n' "$REPORT_TIME"
printf 'Kernel: %s\n' "$(uname -sr)"

printf '\n=== Uptime and load averages ===\n'
uptime

printf '\n=== CPU utilization ===\n'
if CPU_USAGE_PERCENT=$(get_cpu_usage_percent); then
    printf 'Overall CPU utilization (one-second sample): %s%%\n' "$CPU_USAGE_PERCENT"
else
    printf 'WARNING: Could not calculate CPU utilization.\n'
fi

printf '\n=== Memory ===\n'
free -h

MEMORY_USED_PERCENT=$(free -b | awk '$1 == "Mem:" { if ($2 > 0) printf "%d", 100 * ($2 - $7) / $2 }')

if [[ ! "$MEMORY_USED_PERCENT" =~ ^[0-9]+$ ]]; then
    printf 'ERROR: Could not read memory information.\n' >&2
    exit 1
fi

printf 'Estimated memory pressure: %s%% (warning threshold: %s%%)\n' \
    "$MEMORY_USED_PERCENT" "$MEMORY_WARNING_PERCENT"

if (( MEMORY_USED_PERCENT >= MEMORY_WARNING_PERCENT )); then
    printf 'WARNING: Memory pressure is at or above the threshold.\n'
else
    printf 'OK: Memory pressure is below the threshold.\n'
fi

printf '\n=== Root disk space ===\n'
df -h /

DISK_USED_PERCENT=$(df -P / | awk 'NR == 2 { gsub("%", "", $5); print $5 }')

if [[ ! "$DISK_USED_PERCENT" =~ ^[0-9]+$ ]]; then
    printf 'ERROR: Could not read root disk usage.\n' >&2
    exit 1
fi

printf 'Root disk usage: %s%% (warning threshold: %s%%)\n' \
    "$DISK_USED_PERCENT" "$DISK_WARNING_PERCENT"

if (( DISK_USED_PERCENT >= DISK_WARNING_PERCENT )); then
    printf 'WARNING: Root disk use is at or above the threshold.\n'
else
    printf 'OK: Root disk use is below the threshold.\n'
fi

printf '\n=== Filesystems checked in a loop ===\n'
for mount_point in / /boot/efi; do
    if [[ -e "$mount_point" ]]; then
        printf 'Mount point: %s\n' "$mount_point"
        df -h "$mount_point" | tail -n 1
    fi
done

printf '\n=== Processes using the most CPU ===\n'
ps -eo pid,comm,%cpu,%mem --sort=-%cpu | grep -v " ps " | head -n 6

printf '\nReport saved to: %s\n' "$REPORT_FILE"
printf 'Log updated at: %s\n' "$LOG_FILE"
