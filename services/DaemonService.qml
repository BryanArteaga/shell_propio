import QtQuick
import Quickshell
import Quickshell.Io

Item {
    id: root

    readonly property string socketPath: (Quickshell.env("XDG_RUNTIME_DIR") || "/tmp")
        + "/shell-propio-daemon.sock"
    readonly property string binaryPath: Quickshell.shellDir + "/daemon/target/release/shell-propio-daemon"

    property bool connected: false
    property bool metricsReady: false

    // Niri state
    property var niriWorkspaces: []
    property var niriWindows: []
    property bool workspacesReady: false
    property bool windowsReady: false
    property bool overviewOpen: false
    property var layoutNames: []
    property int currentLayoutIdx: 0

    // Brightness
    property bool backlightPresent: false
    property string backlightName: "amdgpu_bl0"
    property int brightnessPercent: 0

    // Audio
    property int volumePercent: 0
    property bool volumeMuted: false
    property int micPercent: 0
    property bool micMuted: false
    property var audioSinks: []
    property var audioSources: []

    // Wi-Fi
    property var wifiNetworks: []
    property var wifiSavedProfiles: []
    property string wifiActiveProfile: ""

    // System metrics & battery
    property real cpuPercent: 0
    property real memoryTotalMb: 0
    property real memoryUsedMb: 0
    property real temperatureC: -1
    property bool batteryPresent: false
    property string batteryName: ""
    property int batteryPercent: 0
    property string batteryStatus: "Unknown"
    property real batteryPowerW: 0
    property real diskTotalGb: 0
    property real diskUsedGb: 0
    property string uptime: ""

    signal niriWorkspacesUpdated(var workspaces)
    signal niriWindowsUpdated(var windows)
    signal audioUpdated(int volume, bool muted, int micVolume, bool micMuted)
    signal audioDevicesUpdated()
    signal wifiStateUpdated()
    signal brightnessUpdated(int percent)

    function sendCommand(payload) {
        if (!sock.connected)
            return false;
        sock.write(JSON.stringify(payload) + "\n");
        sock.flush();
        return true;
    }

    function handleLine(line) {
        const trimmed = line.trim();
        if (!trimmed)
            return;
        try {
            const msg = JSON.parse(trimmed);
            switch (msg.type) {
            case "niri_workspaces":
                if (Array.isArray(msg.data)) {
                    root.niriWorkspaces = msg.data;
                    root.workspacesReady = true;
                    root.niriWorkspacesUpdated(msg.data);
                }
                break;
            case "niri_windows":
                if (Array.isArray(msg.data)) {
                    root.niriWindows = msg.data;
                    root.windowsReady = true;
                    root.niriWindowsUpdated(msg.data);
                }
                break;
            case "niri_workspace_activated":
                if (msg.id >= 0) {
                    let out = "";
                    for (let i = 0; i < root.niriWorkspaces.length; i++) {
                        if (root.niriWorkspaces[i].id === msg.id) {
                            out = root.niriWorkspaces[i].output || "";
                            break;
                        }
                    }
                    const next = root.niriWorkspaces.map(w => {
                        const c = Object.assign({}, w);
                        if (out === "" || c.output === out)
                            c.is_active = (c.id === msg.id);
                        if (msg.focused)
                            c.is_focused = (c.id === msg.id);
                        return c;
                    });
                    root.niriWorkspaces = next;
                    root.niriWorkspacesUpdated(next);
                }
                break;
            case "niri_layouts":
                if (msg.data && Array.isArray(msg.data.names)) {
                    root.layoutNames = msg.data.names;
                    root.currentLayoutIdx = msg.data.current_idx || 0;
                }
                break;
            case "niri_layout_switched":
                if (msg.idx !== undefined)
                    root.currentLayoutIdx = Number(msg.idx) || 0;
                break;
            case "niri_overview":
                root.overviewOpen = Boolean(msg.open);
                break;
            case "brightness":
                root.backlightPresent = Boolean(msg.present);
                if (msg.name)
                    root.backlightName = String(msg.name);
                root.brightnessPercent = Number(msg.percent) || 0;
                root.brightnessUpdated(root.brightnessPercent);
                break;
            case "audio":
                root.volumePercent = Number(msg.volume) || 0;
                root.volumeMuted = Boolean(msg.muted);
                root.micPercent = Number(msg.mic_volume) || 0;
                root.micMuted = Boolean(msg.mic_muted);
                root.audioUpdated(root.volumePercent, root.volumeMuted,
                    root.micPercent, root.micMuted);
                break;
            case "audio_devices":
                if (Array.isArray(msg.sinks))
                    root.audioSinks = msg.sinks;
                if (Array.isArray(msg.sources))
                    root.audioSources = msg.sources;
                root.audioDevicesUpdated();
                break;
            case "wifi_state":
                if (Array.isArray(msg.networks))
                    root.wifiNetworks = msg.networks;
                if (Array.isArray(msg.saved_profiles))
                    root.wifiSavedProfiles = msg.saved_profiles;
                if (msg.active_profile !== undefined)
                    root.wifiActiveProfile = String(msg.active_profile || "");
                root.wifiStateUpdated();
                break;
            case "metrics":
                root.cpuPercent = Number(msg.cpu) || 0;
                root.memoryTotalMb = Number(msg.mem_total) || 0;
                root.memoryUsedMb = Number(msg.mem_used) || 0;
                root.temperatureC = msg.temp !== undefined ? Number(msg.temp) : -1;
                root.batteryPresent = Boolean(msg.bat_present);
                root.batteryName = String(msg.bat_name || "");
                root.batteryPercent = Number(msg.bat_pct) || 0;
                root.batteryStatus = String(msg.bat_status || "Unknown");
                root.batteryPowerW = Number(msg.bat_power) || 0;
                root.diskTotalGb = Number(msg.disk_total) || 0;
                root.diskUsedGb = Number(msg.disk_used) || 0;
                root.uptime = String(msg.uptime || "");
                root.metricsReady = true;
                break;
            }
        } catch (e) {
            console.warn("DaemonService: parse error:", e);
        }
    }

    Process {
        id: daemonProc
        command: [root.binaryPath]
        running: true
        onStarted: connectDelayTimer.restart()
        onExited: (code, status) => {
            root.connected = false;
            sock.connected = false;
            daemonRestartTimer.restart();
        }
    }

    Timer {
        id: daemonRestartTimer
        interval: 1500
        repeat: false
        onTriggered: daemonProc.running = true
    }

    Timer {
        id: connectDelayTimer
        interval: 120
        repeat: false
        onTriggered: sock.connected = true
    }

    Timer {
        id: reconnectTimer
        interval: 500
        repeat: false
        onTriggered: {
            if (daemonProc.running)
                sock.connected = true;
        }
    }

    Socket {
        id: sock
        path: root.socketPath
        connected: false
        parser: SplitParser {
            onRead: line => root.handleLine(line)
        }
        onConnectionStateChanged: {
            root.connected = connected;
            if (!connected && daemonProc.running)
                reconnectTimer.restart();
        }
        onError: err => {
            root.connected = false;
            if (daemonProc.running)
                reconnectTimer.restart();
        }
    }
}
