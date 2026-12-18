import QtQuick
import Quickshell.Io

Item {
    id: root

    property var daemonService: null
    readonly property bool useDaemon: root.daemonService !== null
        && root.daemonService.connected
        && root.daemonService.metricsReady
    property int refreshInterval: 2000
    property real cpuPercent: 0
    property real memoryUsedMb: 0
    property real memoryTotalMb: 0
    readonly property real memoryPercent: memoryTotalMb > 0
        ? Math.round(memoryUsedMb / memoryTotalMb * 100) : 0
    property real temperatureC: -1
    property string batteryName: ""
    property bool batteryPresent: false
    property int batteryPercent: 0
    property string batteryStatus: "Desconocido"
    property real batteryPowerW: 0
    property real diskUsedGb: 0
    property real diskTotalGb: 0
    property bool ready: false
    readonly property real diskPercent: diskTotalGb > 0
        ? Math.round(diskUsedGb / diskTotalGb * 100) : 0
    property string uptime: ""

    property real _lastCpuTotal: 0
    property real _lastCpuIdle: 0

    function updateMetrics(output) {
        const lines = output.trim().split(/\r?\n/);
        if (lines.length < 9) {
            console.warn("SystemMetrics: incomplete snapshot:", JSON.stringify(output));
            return;
        }

        const cpu = lines[0].trim().split(/\s+/).map(Number);
        if (cpu.length < 2 || !cpu.every(value => !isNaN(value))) {
            console.warn("SystemMetrics: invalid /proc/stat values:", lines[0]);
            return;
        }
        const totalDelta = cpu[0] - root._lastCpuTotal;
        const idleDelta = cpu[1] - root._lastCpuIdle;
        if (totalDelta > 0) {
            root.cpuPercent = Math.round(Math.max(0, Math.min(100,
                (totalDelta - idleDelta) / totalDelta * 100)));
        }
        root._lastCpuTotal = cpu[0];
        root._lastCpuIdle = cpu[1];

        const memory = lines[1].trim().split(/\s+/).map(Number);
        if (memory.length < 2 || !memory.every(value => !isNaN(value))) {
            console.warn("SystemMetrics: invalid free -m output:", lines[1]);
            return;
        }
        root.memoryTotalMb = memory[0];
        root.memoryUsedMb = memory[1];

        const temperature = parseFloat(lines[2]);
        root.temperatureC = !isNaN(temperature)
            ? (temperature > 1000 ? temperature / 1000 : temperature) : -1;

        root.batteryName = lines[3].trim();
        root.batteryPresent = root.batteryName.length > 0;
        const batteryPercent = parseInt(lines[4], 10);
        if (!isNaN(batteryPercent))
            root.batteryPercent = batteryPercent;
        if (lines[5].trim().length > 0)
            root.batteryStatus = lines[5].trim();

        const power = parseFloat(lines[6]);
        if (!isNaN(power))
            root.batteryPowerW = power;

        const disk = lines[7].trim().split(/\s+/).map(Number);
        if (disk.length < 2 || !disk.every(value => !isNaN(value)) || disk[0] <= 0) {
            console.warn("SystemMetrics: invalid df output:", lines[7]);
            return;
        }
        root.diskTotalGb = Math.round(disk[0] / 1073741824 * 10) / 10;
        root.diskUsedGb = Math.round(disk[1] / 1073741824 * 10) / 10;

        root.uptime = lines[8].trim();
        if (root.uptime.length === 0) {
            console.warn("SystemMetrics: uptime -p returned no data");
            return;
        }
        root.ready = true;
    }

    Process {
        id: metricsQuery
        running: !root.useDaemon
        command: [
            "sh", "-c",
            "cpu=$(awk '/^cpu / {total=0; for(i=2;i<=9;i++) total+=$i; idle=$5+$6; printf \"%.0f %.0f\", total, idle; exit}' /proc/stat); " +
            "memory=$(free -m | awk '/^Mem:/ {printf \"%.0f %.0f\", $2, $3}'); " +
            "temperature=$(for f in /sys/class/thermal/thermal_zone*/temp /sys/class/hwmon/hwmon*/temp*_input; do [ -r \"$f\" ] && { cat \"$f\"; break; }; done); " +
            "battery_dir=$(for d in /sys/class/power_supply/BAT*; do [ -d \"$d\" ] && { echo \"$d\"; break; }; done); " +
            "battery_name=${battery_dir##*/}; battery_percent=; battery_status=; battery_power=0; " +
            "if [ -n \"$battery_dir\" ]; then " +
            "battery_percent=$(cat \"$battery_dir/capacity\" 2>/dev/null); " +
            "battery_status=$(cat \"$battery_dir/status\" 2>/dev/null); " +
            "battery_power=$(cat \"$battery_dir/power_now\" 2>/dev/null); " +
            "if [ -z \"$battery_power\" ]; then current=$(cat \"$battery_dir/current_now\" 2>/dev/null); voltage=$(cat \"$battery_dir/voltage_now\" 2>/dev/null); battery_power=$(awk -v c=\"$current\" -v v=\"$voltage\" 'BEGIN {printf \"%.0f\", c*v/1000000}'); fi; " +
            "battery_power=$(awk -v p=\"$battery_power\" 'BEGIN {if (p<0) p=-p; printf \"%.2f\", p/1000000}'); fi; " +
            "disk=$(df -B1 --output=size,used / | awk 'NR==2 {print $1, $2}'); " +
            "up=$(uptime -p | sed 's/^up[[:space:]]*//'); " +
            "printf \"%s\\n%s\\n%s\\n%s\\n%s\\n%s\\n%s\\n%s\\n%s\\n\" \"$cpu\" \"$memory\" \"$temperature\" \"$battery_name\" \"$battery_percent\" \"$battery_status\" \"$battery_power\" \"$disk\" \"$up\""
        ]
        stdout: StdioCollector {
            onStreamFinished: root.updateMetrics(text)
        }
        stderr: StdioCollector {
            onStreamFinished: {
                if (text.trim().length > 0)
                    console.warn("SystemMetrics:", text.trim());
            }
        }
        onExited: (code, status) => {
            if (code !== 0)
                console.warn("SystemMetrics: metrics query failed with exit code", code);
        }
    }

    function syncFromDaemon() {
        if (!root.useDaemon)
            return;
        root.cpuPercent = root.daemonService.cpuPercent;
        root.memoryUsedMb = root.daemonService.memoryUsedMb;
        root.memoryTotalMb = root.daemonService.memoryTotalMb;
        root.temperatureC = root.daemonService.temperatureC;
        root.batteryName = root.daemonService.batteryName;
        root.batteryPresent = root.daemonService.batteryPresent;
        root.batteryPercent = root.daemonService.batteryPercent;
        root.batteryStatus = root.daemonService.batteryStatus;
        root.batteryPowerW = root.daemonService.batteryPowerW;
        root.diskUsedGb = root.daemonService.diskUsedGb;
        root.diskTotalGb = root.daemonService.diskTotalGb;
        root.uptime = root.daemonService.uptime;
        root.ready = true;
    }

    Connections {
        target: root.daemonService
        function onConnectedChanged() { root.syncFromDaemon(); }
        function onMetricsReadyChanged() { root.syncFromDaemon(); }
        function onCpuPercentChanged() { root.syncFromDaemon(); }
        function onBatteryPercentChanged() { root.syncFromDaemon(); }
        function onBatteryStatusChanged() { root.syncFromDaemon(); }
        function onUptimeChanged() { root.syncFromDaemon(); }
    }

    Timer {
        interval: Math.max(1000, Math.min(5000, root.refreshInterval))
        running: !root.useDaemon
        repeat: true
        onTriggered: {
            if (!metricsQuery.running)
                metricsQuery.running = true;
        }
    }

}
