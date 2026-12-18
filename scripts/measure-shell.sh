#!/usr/bin/env bash

set -uo pipefail
export LC_ALL=C

usage() {
    cat <<'EOF'
Usage: scripts/measure-shell.sh

Guided Quickshell measurement. It records an idle baseline, then prompts for
each UI state. Press Enter to start a sample, "s" to skip, or "q" to finish.

Environment overrides:
  SHELL_PROFILE_IDLE_SECONDS   Idle baseline duration (default: 60)
  SHELL_PROFILE_STAGE_SECONDS  Duration per UI state (default: 30)
  SHELL_PROFILE_INTERVAL       Sampling interval in seconds (default: 1)
  SHELL_PROFILE_DIR            Output directory
EOF
}

if [[ "${1:-}" == "--help" || "${1:-}" == "-h" ]]; then
    usage
    exit 0
fi

valid_positive_integer() {
    [[ "$1" =~ ^[1-9][0-9]*$ ]]
}

idle_seconds="${SHELL_PROFILE_IDLE_SECONDS:-60}"
stage_seconds="${SHELL_PROFILE_STAGE_SECONDS:-30}"
sample_interval="${SHELL_PROFILE_INTERVAL:-1}"
for value in "$idle_seconds" "$stage_seconds" "$sample_interval"; do
    if ! valid_positive_integer "$value"; then
        echo "Las duraciones deben ser enteros positivos." >&2
        exit 2
    fi
done

state_home="${XDG_STATE_HOME:-$HOME/.local/state}"
output_dir="${SHELL_PROFILE_DIR:-$state_home/shell-propio/perf}"
if ! mkdir -p "$output_dir"; then
    echo "No se pudo crear el directorio de salida: $output_dir" >&2
    exit 1
fi

timestamp="$(date +%Y%m%d-%H%M%S)"
csv_path="$output_dir/capture-$timestamp.csv"
summary_path="$output_dir/summary-$timestamp.csv"
if ! printf 'timestamp,phase,second,quickshell_cpu_pct,quickshell_rss_mb,daemon_cpu_pct,daemon_rss_mb,shell_cpu_pct,shell_rss_mb,system_cpu_pct,memory_used_pct,gpu_busy_pct\n' > "$csv_path"; then
    echo "No se pudo crear el archivo de captura: $csv_path" >&2
    exit 1
fi

ticks_per_second="$(getconf CLK_TCK 2>/dev/null || printf '100')"
page_size="$(getconf PAGESIZE 2>/dev/null || printf '4096')"
declare -A previous_process_ticks=()
previous_system_total=0
previous_system_idle=0

sample_processes() {
    local pid comm role stat_data rest ticks rss_pages old_ticks delta
    local cpu_hundredths rss_hundredths
    local qs_cpu=0 qs_rss=0 daemon_cpu=0 daemon_rss=0

    while read -r pid comm; do
        case "$comm" in
            quickshell|qs) role="quickshell" ;;
            shell-propio-da*) role="daemon" ;;
            *) continue ;;
        esac
        [[ -r "/proc/$pid/stat" ]] || continue
        stat_data="$(<"/proc/$pid/stat")"
        rest="${stat_data##*) }"
        read -r -a fields <<< "$rest"
        ((${#fields[@]} >= 22)) || continue
        ticks=$((fields[11] + fields[12]))
        rss_pages="${fields[21]}"
        old_ticks="${previous_process_ticks[$pid]:-$ticks}"
        delta=$((ticks - old_ticks))
        ((delta < 0)) && delta=0
        previous_process_ticks[$pid]="$ticks"
        cpu_hundredths=$((delta * 10000 / ticks_per_second / sample_interval))
        rss_hundredths=$((rss_pages * page_size * 100 / 1048576))

        if [[ "$role" == "quickshell" ]]; then
            qs_cpu=$((qs_cpu + cpu_hundredths))
            qs_rss=$((qs_rss + rss_hundredths))
        else
            daemon_cpu=$((daemon_cpu + cpu_hundredths))
            daemon_rss=$((daemon_rss + rss_hundredths))
        fi
    done < <(ps -eo pid=,comm=)

    printf -v quickshell_cpu '%d.%02d' "$((qs_cpu / 100))" "$((qs_cpu % 100))"
    printf -v quickshell_rss '%d.%02d' "$((qs_rss / 100))" "$((qs_rss % 100))"
    printf -v daemon_cpu_out '%d.%02d' "$((daemon_cpu / 100))" "$((daemon_cpu % 100))"
    printf -v daemon_rss_out '%d.%02d' "$((daemon_rss / 100))" "$((daemon_rss % 100))"
    printf -v shell_cpu '%d.%02d' "$(((qs_cpu + daemon_cpu) / 100))" "$(((qs_cpu + daemon_cpu) % 100))"
    printf -v shell_rss '%d.%02d' "$(((qs_rss + daemon_rss) / 100))" "$(((qs_rss + daemon_rss) % 100))"
}

sample_system() {
    local cpu user nice system idle iowait irq softirq steal total idle_total delta busy
    local memory_key memory_value memory_total=0 memory_available=0 percent_hundredths
    read -r cpu user nice system idle iowait irq softirq steal _ < /proc/stat
    total=$((user + nice + system + idle + iowait + irq + softirq + steal))
    idle_total=$((idle + iowait))
    system_cpu="0.00"
    if ((previous_system_total > 0 && total > previous_system_total)); then
        delta=$((total - previous_system_total))
        busy=$((delta - (idle_total - previous_system_idle)))
        ((busy < 0)) && busy=0
        percent_hundredths=$((busy * 10000 / delta))
        printf -v system_cpu '%d.%02d' \
            "$((percent_hundredths / 100))" "$((percent_hundredths % 100))"
    fi
    previous_system_total="$total"
    previous_system_idle="$idle_total"

    while read -r memory_key memory_value _; do
        case "$memory_key" in
            MemTotal:) memory_total="$memory_value" ;;
            MemAvailable:) memory_available="$memory_value" ;;
        esac
    done < /proc/meminfo
    memory_used="0.00"
    if ((memory_total > 0)); then
        percent_hundredths=$(((memory_total - memory_available) * 10000 / memory_total))
        printf -v memory_used '%d.%02d' \
            "$((percent_hundredths / 100))" "$((percent_hundredths % 100))"
    fi

    local file value gpu_sum=0 gpu_count=0 gpu_hundredths
    for file in /sys/class/drm/card*/device/gpu_busy_percent; do
        [[ -r "$file" ]] || continue
        read -r value < "$file"
        [[ "$value" =~ ^[0-9]+$ ]] || continue
        gpu_sum=$((gpu_sum + value))
        gpu_count=$((gpu_count + 1))
    done
    if ((gpu_count > 0)); then
        gpu_hundredths=$((gpu_sum * 100 / gpu_count))
        printf -v gpu_busy '%d.%02d' \
            "$((gpu_hundredths / 100))" "$((gpu_hundredths % 100))"
    else
        gpu_busy="NA"
    fi
}

sample_stage() {
    local phase="$1" seconds="$2" second now
    previous_process_ticks=()
    previous_system_total=0
    previous_system_idle=0
    sample_processes
    sample_system

    echo "Registrando $phase durante $seconds s..."
    for ((second = 1; second <= seconds; second++)); do
        sleep "$sample_interval"
        sample_processes
        sample_system
        printf -v now '%(%Y-%m-%dT%H:%M:%S%z)T' -1
        printf '%s,%s,%d,%s,%s,%s,%s,%s,%s,%s,%s,%s\n' \
            "$now" "$phase" "$second" "$quickshell_cpu" "$quickshell_rss" \
            "$daemon_cpu_out" "$daemon_rss_out" "$shell_cpu" "$shell_rss" \
            "$system_cpu" "$memory_used" "$gpu_busy" >> "$csv_path"
        printf '\r  %s: %d/%d s' "$phase" "$second" "$seconds"
    done
    printf '\n'
}

shell_count="$(ps -eo comm= | awk '$1 == "quickshell" || $1 == "qs" { count++ } END { print count + 0 }')"
if ((shell_count == 0)); then
    echo "Aviso: no detecto el proceso Quickshell; verifica que la shell esté iniciada."
fi

echo "CSV: $csv_path"
echo "Deja el escritorio quieto; empieza la medición base."
sample_stage "idle" "$idle_seconds"

steps=(
    "launcher|Pulsa Enter y abre el launcher inmediatamente"
    "notch|Pulsa Enter y expande el notch inmediatamente"
    "control_center|Pulsa Enter y abre el Control Center inmediatamente"
    "notifications|Pulsa Enter y abre el centro de notificaciones inmediatamente"
    "wallpaper_picker|Pulsa Enter y abre el selector de wallpapers inmediatamente"
    "desktop_widgets|Pulsa Enter y muestra los widgets inmediatamente"
    "niri_overview|Pulsa Enter y abre Overview de Niri inmediatamente"
)

for step in "${steps[@]}"; do
    phase="${step%%|*}"
    instruction="${step#*|}"
    read -r -p "$instruction; déjalo visible durante ${stage_seconds}s. [Enter/s omitir/q salir] " answer || break
    case "$answer" in
        q|Q) break ;;
        s|S) echo "Omitido: $phase"; continue ;;
    esac
    sample_stage "$phase" "$stage_seconds"
done

if ! awk -F, '
    NR == 1 { next }
    {
        phase = $2
        count[phase]++
        for (i = 4; i <= 11; i++)
            sum[phase, i] += $i
        if ($12 ~ /^[0-9]+([.][0-9]+)?$/) {
            gpu_sum[phase] += $12
            gpu_count[phase]++
        }
    }
    END {
        print "phase,samples,avg_quickshell_cpu_pct,avg_quickshell_rss_mb,avg_daemon_cpu_pct,avg_daemon_rss_mb,avg_shell_cpu_pct,avg_shell_rss_mb,avg_system_cpu_pct,avg_memory_used_pct,avg_gpu_busy_pct"
        split("idle launcher notch control_center notifications wallpaper_picker desktop_widgets niri_overview", order, " ")
        for (j = 1; order[j] != ""; j++) {
            phase = order[j]
            if (!count[phase])
                continue
            printf "%s,%d", phase, count[phase]
            for (i = 4; i <= 11; i++)
                printf ",%.2f", sum[phase, i] / count[phase]
            if (gpu_count[phase])
                printf ",%.2f\n", gpu_sum[phase] / gpu_count[phase]
            else
                print ",NA"
        }
    }' "$csv_path" > "$summary_path"; then
    echo "No se pudo generar el resumen de captura." >&2
    exit 1
fi

echo "Captura terminada."
echo "Datos por segundo: $csv_path"
echo "Promedios por fase: $summary_path"
