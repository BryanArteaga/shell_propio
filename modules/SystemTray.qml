import QtQuick
import QtQuick.Effects
import QtQuick.Layouts
import Quickshell
import Quickshell.Io
import Quickshell.Networking
import "../components" as Components
import "../components/tray" as TrayPanels
import "../services" as Services

Item {
    id: root

    property var parentWindow: null
    property var bluetoothService: null
    property var shellConfig: null
    property var daemonService: null
    readonly property bool useDaemon: root.daemonService !== null && root.daemonService.connected
    property bool wifiMenuOpen: false
    property bool bluetoothMenuOpen: false
    property bool batteryMenuOpen: false
    property string audioMenuMode: ""
    readonly property bool audioMenuOpen: audioMenuMode !== ""
    property bool powerProfilesAvailable: false
    property string powerProfile: "balanced"
    property string cpuGovernor: ""
    property var audioSinks: []
    property var audioSources: []
    property var audioStreams: []
    property string audioSinkPanelView: "apps"
    property bool appVolumeDragging: false
    property string pendingWifiSsid: ""
    property string wifiPassword: ""
    property var wifiNetworks: []
    property var wifiSavedProfiles: []
    property string wifiActiveProfile: ""
    property color surfaceColor: Services.ShellConfig.bgPrimary
    property color textColor: Services.ShellConfig.textPrimary
    property color mutedColor: Services.ShellConfig.textSecondary
    property color accentColor: Services.ShellConfig.accentColor
    property color chargingColor: Services.ShellConfig.themePolarity === "light"
        ? "#40a02b" : "#a6e3a1"
    property color lowBatteryColor: Services.ShellConfig.themePolarity === "light"
        ? "#d20f39" : "#f38ba8"
    property string fontFamily: "Red Hat Text"
    property string iconFontFamily: "Symbols Nerd Font"

    readonly property Item keyboardInputItem: kbdPill
    readonly property Item mediaControlsInputItem: mediaControlsPill
    readonly property Item wifiInputItem: wifiPill
    readonly property Item bluetoothInputItem: bluetoothPill
    readonly property Item batteryInputItem: batPill
    readonly property Item powerInputItem: powerPill

    signal powerMenuRequested()

    // --- Battery state (/sys/class/power_supply/) ---
    property string batteryName: "BAT0"
    property int batteryPercent: 0
    property string batteryStatus: "Unknown"
    property bool batteryPresent: false
    property string batteryCarePath: ""
    property bool batteryCareAvailable: false
    property bool batteryCareEnabled: false
    property bool batteryCareBusy: false
    readonly property real batteryPowerW: root.useDaemon ? root.daemonService.batteryPowerW : 0

    // --- Brightness state (/sys/class/backlight/) ---
    property string backlightName: "amdgpu_bl0"
    property int backlightCur: 0
    property int backlightMax: 1
    property bool backlightPresent: false
    readonly property int brightnessPercent: root.useDaemon
        ? root.daemonService.brightnessPercent
        : (backlightMax > 0
            ? Math.max(0, Math.min(100, Math.round((backlightCur / backlightMax) * 100)))
            : 0)

    // --- Volume & Mic state (wpctl + pactl subscribe) ---
    property int wpctlVolume: 0
    property bool wpctlMuted: false
    readonly property int volumePercent: root.useDaemon ? root.daemonService.volumePercent : wpctlVolume
    readonly property bool volumeMuted: root.useDaemon ? root.daemonService.volumeMuted : wpctlMuted

    property int wpctlMicVolume: 0
    property bool wpctlMicMuted: false
    readonly property int micPercent: root.useDaemon ? root.daemonService.micPercent : wpctlMicVolume
    readonly property bool micMuted: root.useDaemon ? root.daemonService.micMuted : wpctlMicMuted

    // --- Wi-Fi state (Quickshell.Networking) ---
    readonly property var wifiDevice: {
        const devs = Networking.devices.values;
        if (!devs)
            return null;
        for (let i = 0; i < devs.length; i++) {
            if (devs[i].type === DeviceType.Wifi)
                return devs[i];
        }
        return null;
    }

    readonly property var connectedWifi: {
        if (!wifiDevice || !wifiDevice.networks)
            return null;
        const nets = wifiDevice.networks.values;
        for (let i = 0; i < nets.length; i++) {
            if (nets[i].connected)
                return nets[i];
        }
        return null;
    }

    readonly property bool wifiConnected: wifiDevice !== null && wifiDevice.connected
    readonly property bool wifiRadioEnabled: Networking.wifiEnabled
    readonly property string wifiLabel: {
        if (!Networking.wifiEnabled || !wifiConnected)
            return "Desconectado";
        if (connectedWifi && connectedWifi.name)
            return connectedWifi.name;
        return "Wi-Fi";
    }

    // --- Keyboard layout state (niri msg -j keyboard-layouts) ---
    property var layoutNames: []
    property int currentLayoutIdx: 0
    readonly property string layoutCode: {
        const name = (layoutNames && layoutNames.length > currentLayoutIdx)
            ? String(layoutNames[currentLayoutIdx])
            : "";
        if (/spanish|español|latam|\bes\b/i.test(name))
            return "ES";
        if (/english|inglés|\bus\b|\ben\b/i.test(name))
            return "EN";
        if (name.length >= 2)
            return name.slice(0, 2).toUpperCase();
        return "ES";
    }

    function splitNmcliFields(line) {
        const fields = [];
        let value = "";
        let escaped = false;
        for (let i = 0; i < line.length; i++) {
            const ch = line[i];
            if (escaped) {
                value += ch;
                escaped = false;
            } else if (ch === "\\") {
                escaped = true;
            } else if (ch === ":") {
                fields.push(value);
                value = "";
            } else {
                value += ch;
            }
        }
        fields.push(value);
        return fields;
    }

    function loadWifiNetworks(output) {
        const networks = [];
        const lines = output.trim().split("\n");
        for (let i = 0; i < lines.length; i++) {
            const fields = root.splitNmcliFields(lines[i]);
            if (fields.length < 4 || fields[1].length === 0)
                continue;
            networks.push({
                active: fields[0] === "*",
                ssid: fields[1],
                signal: parseInt(fields[2], 10) || 0,
                security: fields[3],
                saved: root.wifiSavedProfiles.some(profile => profile.name === fields[1])
            });
        }
        root.wifiNetworks = networks;
    }

    function loadWifiProfiles(output) {
        const profiles = [];
        const lines = output.trim().split(/\r?\n/);
        for (let i = 0; i < lines.length; i++) {
            const fields = lines[i].split("\t");
            if (fields.length < 3)
                continue;
            const name = root.splitNmcliFields(fields[0])[0];
            const uuid = root.splitNmcliFields(fields[1])[0];
            const ssid = root.splitNmcliFields(fields[2])[0];
            if (name.length > 0 && uuid.length > 0)
                profiles.push({ name: name, uuid: uuid, ssid: ssid || name });
        }
        root.wifiSavedProfiles = profiles;
        root.wifiNetworks = root.wifiNetworks.map(network => ({
            active: network.active,
            ssid: network.ssid,
            signal: network.signal,
            security: network.security,
            saved: profiles.some(profile => profile.ssid === network.ssid
                || profile.name === network.ssid)
        }));
    }

    function connectWifi(ssid) {
        if (!ssid)
            return;
        const savedProfile = root.wifiSavedProfiles.find(profile => profile.ssid === ssid
            || profile.name === ssid);
        const pwd = root.wifiPassword;
        root.pendingWifiSsid = "";
        root.wifiPassword = "";
        if (root.useDaemon && root.daemonService.sendCommand({
            cmd: "wifi_connect",
            ssid: ssid,
            password: pwd,
            uuid: (savedProfile && pwd.length === 0) ? savedProfile.uuid : ""
        }))
            return;
        if (savedProfile && pwd.length === 0) {
            wifiConnectProc.exec(["nmcli", "connection", "up", "uuid", savedProfile.uuid]);
        } else {
            const args = ["nmcli", "device", "wifi", "connect", ssid];
            if (pwd.length > 0)
                args.push("password", pwd);
            wifiConnectProc.exec(args);
        }
    }

    function requestWifiConnection(network) {
        if (network.saved || network.security.length === 0) {
            root.connectWifi(network.ssid);
        } else {
            root.pendingWifiSsid = network.ssid;
            root.wifiPassword = "";
        }
    }

    function disconnectWifi() {
        const profile = root.wifiActiveProfile.length > 0
            ? root.wifiActiveProfile
            : (root.connectedWifi ? root.connectedWifi.name : "");
        if (!profile)
            return;
        if (root.useDaemon && root.daemonService.sendCommand({
            cmd: "wifi_disconnect",
            uuid: root.wifiActiveProfile.length > 0 ? profile : "",
            id: root.wifiActiveProfile.length > 0 ? "" : profile
        }))
            return;
        wifiConnectProc.exec(root.wifiActiveProfile.length > 0
            ? ["nmcli", "connection", "down", "uuid", profile]
            : ["nmcli", "connection", "down", "id", profile]);
    }

    function setVolumePercent(value) {
        const limit = root.shellConfig
            ? Number(root.shellConfig.getSetting("volumeLimit")) : 150;
        const pct = Math.max(0, Math.min(limit, Math.round(value)));
        if (root.useDaemon && root.daemonService.sendCommand({ cmd: "set_volume", pct: pct }))
            return;
        volStepProc.exec([
            "wpctl", "set-volume", "-l", (limit / 100).toFixed(2),
            "@DEFAULT_AUDIO_SINK@", (pct / 100).toFixed(2)
        ]);
    }

    function setBrightnessPercent(value) {
        if (!root.backlightPresent)
            return;
        const pct = Math.max(0, Math.min(100, Math.round(value)));
        if (root.useDaemon && root.daemonService.sendCommand({ cmd: "set_brightness", pct: pct }))
            return;
        brightnessStepProc.exec(["brightnessctl", "-d", root.backlightName, "set", pct + "%"]);
    }

    function refreshWifi() {
        if (root.useDaemon && root.daemonService.sendCommand({ cmd: "wifi_refresh" }))
            return;
        wifiScanProc.exec(["nmcli", "-t", "-e", "yes", "-f", "IN-USE,SSID,SIGNAL,SECURITY",
            "device", "wifi", "list"]);
        wifiProfilesProc.running = true;
        wifiActiveProfileProc.running = true;
    }

    function scanWifi() {
        if (root.useDaemon && root.daemonService.sendCommand({ cmd: "wifi_scan" }))
            return;
        wifiRescanProc.running = true;
    }

    function toggleWifiRadio() {
        if (root.useDaemon && root.daemonService.sendCommand({
            cmd: "wifi_toggle",
            state: Networking.wifiEnabled ? "off" : "on"
        }))
            return;
        wifiRadioProc.exec(["nmcli", "radio", "wifi", Networking.wifiEnabled ? "off" : "on"]);
    }

    function closePopovers() {
        root.wifiMenuOpen = false;
        root.bluetoothMenuOpen = false;
        root.batteryMenuOpen = false;
        root.audioMenuMode = "";
    }

    function refreshPowerProfile() {
        if (!powerProfileQuery.running)
            powerProfileQuery.running = true;
    }

    function setPowerProfile(profile) {
        if (!root.powerProfilesAvailable)
            return;
        root.powerProfile = profile;
        powerProfileSetProc.exec(["powerprofilesctl", "set", profile]);
    }

    function refreshBatteryCare() {
        if (!batteryCareQuery.running)
            batteryCareQuery.running = true;
    }

    function setBatteryCare(enabled) {
        if (!root.batteryCareAvailable || root.batteryCareBusy
                || batteryCareSetProc.running)
            return;
        root.batteryCareBusy = true;
        batteryCareSetProc.exec([
            "pkexec", "/bin/sh", "-c",
            "printf '%s\\n' \"$1\" > \"$2\"",
            "--", enabled ? "1" : "0", root.batteryCarePath
        ]);
    }

    Process {
        id: batteryCareQuery
        command: [
            "sh", "-c",
            "for f in /sys/bus/platform/drivers/ideapad_acpi/*/conservation_mode; do " +
            "[ -r \"$f\" ] || continue; printf '%s\\n' \"$f\"; cat \"$f\"; exit 0; done; exit 1"
        ]
        stdout: StdioCollector {
            onStreamFinished: {
                const lines = text.trim().split(/\r?\n/);
                const path = lines.length > 1 ? lines[0].trim() : "";
                const value = lines.length > 1 ? lines[1].trim() : "";
                root.batteryCareAvailable = path.length > 0
                    && (value === "0" || value === "1");
                if (root.batteryCareAvailable) {
                    root.batteryCarePath = path;
                    root.batteryCareEnabled = value === "1";
                } else {
                    root.batteryCarePath = "";
                    root.batteryCareEnabled = false;
                }
            }
        }
        onExited: (code, status) => {
            if (code !== 0) {
                root.batteryCareAvailable = false;
                root.batteryCarePath = "";
                root.batteryCareEnabled = false;
            }
        }
    }

    Process {
        id: batteryCareSetProc
        onExited: (code, status) => {
            root.batteryCareBusy = false;
            if (code !== 0)
                console.warn("SystemTray: could not change battery care mode (exit code", code, ")");
            root.refreshBatteryCare();
        }
    }

    Process {
        id: powerProfileQuery
        command: ["sh", "-c", "powerprofilesctl get 2>/dev/null || echo 'UNAVAILABLE'; cat /sys/devices/system/cpu/cpu0/cpufreq/scaling_governor 2>/dev/null || true"]
        stdout: StdioCollector {
            onStreamFinished: {
                const lines = text.trim().split(/\r?\n/);
                if (lines.length >= 1) {
                    const prof = lines[0].trim();
                    if (prof && prof !== "UNAVAILABLE") {
                        root.powerProfilesAvailable = true;
                        root.powerProfile = prof;
                    } else {
                        root.powerProfilesAvailable = false;
                    }
                }
                if (lines.length >= 2)
                    root.cpuGovernor = lines[1].trim();
            }
        }
    }

    Process {
        id: powerProfileSetProc
        onExited: (code, status) => root.refreshPowerProfile()
    }

    function refreshAudioDevices() {
        if (root.useDaemon && root.daemonService.sendCommand({ cmd: "refresh_audio_devices" }))
            return;
        if (!audioStatusProc.running)
            audioStatusProc.running = true;
    }

    function refreshAppVolumes() {
        if (!appVolumeQuery.running)
            appVolumeQuery.running = true;
    }

    function parseAppVolumes(output) {
        try {
            const streams = JSON.parse(output);
            if (!Array.isArray(streams))
                throw new Error("expected a stream list");

            root.audioStreams = streams.map(stream => {
                const properties = stream.properties || {};
                const appName = String(properties["application.name"]
                    || properties["application.process.binary"]
                    || properties["media.name"] || "Aplicación");
                const mediaName = String(properties["media.name"] || "");
                const channels = Object.values(stream.volume || {});
                const levels = channels.map(channel => {
                    const percent = Number.parseFloat(String(channel.value_percent || ""));
                    if (Number.isFinite(percent))
                        return percent;
                    const raw = Number(channel.value);
                    return Number.isFinite(raw) ? raw * 100 / 65536 : NaN;
                }).filter(value => Number.isFinite(value));
                const volume = levels.length > 0
                    ? Math.round(levels.reduce((sum, value) => sum + value, 0) / levels.length)
                    : 0;

                return {
                    id: Number(stream.index),
                    name: appName,
                    mediaName: mediaName !== appName ? mediaName : "",
                    iconName: String(properties["application.icon_name"] || ""),
                    percent: Math.max(0, volume),
                    muted: Boolean(stream.mute)
                };
            }).filter(stream => Number.isInteger(stream.id) && stream.id >= 0);
        } catch (error) {
            console.warn("SystemTray: failed to parse per-application audio streams:", error);
        }
    }

    function parseWpctlAudio(output) {
        const lines = output.split(/\r?\n/);
        const sinks = [];
        const sources = [];
        let section = "";
        let inAudio = false;
        for (let i = 0; i < lines.length; i++) {
            const line = lines[i];
            if (/^Audio\s*$/.test(line)) {
                inAudio = true;
                continue;
            }
            if (inAudio && /^(Video|Settings)\s*$/.test(line)) {
                break;
            }
            if (!inAudio)
                continue;
            if (/Sinks:\s*$/.test(line)) {
                section = "sinks";
                continue;
            }
            if (/Sources:\s*$/.test(line)) {
                section = "sources";
                continue;
            }
            if (/Filters:\s*$|Streams:\s*$|Devices:\s*$/.test(line)) {
                section = "";
                continue;
            }
            if (section === "sinks" || section === "sources") {
                const m = line.match(/[│\s]*([*\s])\s*(\d+)\.\s+(.+?)\s*(?:\[vol:.*\])?\s*$/);
                if (m) {
                    const name = m[3].trim();
                    if (section === "sources" && /\.monitor\b/i.test(name))
                        continue;
                    const item = { id: m[2], name: name, active: m[1] === "*" };
                    if (section === "sinks")
                        sinks.push(item);
                    else
                        sources.push(item);
                }
            }
        }
        root.audioSinks = sinks;
        root.audioSources = sources;
    }

    Connections {
        target: root.bluetoothService
        function onPoweredChanged() {
            if (!root.bluetoothService || !root.bluetoothService.powered)
                root.bluetoothMenuOpen = false;
        }
    }

    implicitHeight: 28
    implicitWidth: trayRow.implicitWidth
    height: implicitHeight
    width: implicitWidth

    function syncDaemonState() {
        if (!root.useDaemon)
            return;
        root.batteryName = root.daemonService.batteryName;
        root.batteryPercent = root.daemonService.batteryPercent;
        root.batteryStatus = root.daemonService.batteryStatus;
        root.batteryPresent = root.daemonService.batteryPresent;
        root.backlightPresent = root.daemonService.backlightPresent;
        root.backlightName = root.daemonService.backlightName;
        if (Array.isArray(root.daemonService.layoutNames) && root.daemonService.layoutNames.length > 0)
            root.layoutNames = root.daemonService.layoutNames;
        root.currentLayoutIdx = root.daemonService.currentLayoutIdx;
        if (Array.isArray(root.daemonService.audioSinks))
            root.audioSinks = root.daemonService.audioSinks;
        if (Array.isArray(root.daemonService.audioSources))
            root.audioSources = root.daemonService.audioSources;
        if (Array.isArray(root.daemonService.wifiNetworks))
            root.wifiNetworks = root.daemonService.wifiNetworks;
        if (Array.isArray(root.daemonService.wifiSavedProfiles))
            root.wifiSavedProfiles = root.daemonService.wifiSavedProfiles;
        root.wifiActiveProfile = root.daemonService.wifiActiveProfile || "";
    }

    Connections {
        target: root.daemonService
        function onConnectedChanged() { root.syncDaemonState(); }
        function onMetricsReadyChanged() { root.syncDaemonState(); }
        function onBatteryPercentChanged() { root.syncDaemonState(); }
        function onBatteryStatusChanged() { root.syncDaemonState(); }
        function onBacklightPresentChanged() { root.syncDaemonState(); }
        function onLayoutNamesChanged() { root.syncDaemonState(); }
        function onCurrentLayoutIdxChanged() { root.syncDaemonState(); }
        function onAudioDevicesUpdated() { root.syncDaemonState(); }
        function onWifiStateUpdated() { root.syncDaemonState(); }
    }

    // Detect battery directory under /sys/class/power_supply/
    Process {
        id: detectBattery
        command: ["sh", "-c", "ls /sys/class/power_supply/ 2>/dev/null | grep -m1 '^BAT' || true"]
        running: !root.useDaemon
        stdout: StdioCollector {
            onStreamFinished: {
                const name = text.trim();
                if (name.length > 0) {
                    root.batteryName = name;
                    root.batteryPresent = true;
                    batCapFile.reload();
                    batStatusFile.reload();
                } else {
                    root.batteryPresent = false;
                }
            }
        }
    }

    FileView {
        id: batCapFile
        path: "/sys/class/power_supply/" + root.batteryName + "/capacity"
        preload: true
        printErrors: false
        onLoaded: {
            const v = parseInt(text().trim(), 10);
            if (!isNaN(v)) {
                root.batteryPercent = v;
                root.batteryPresent = true;
            }
        }
    }

    FileView {
        id: batStatusFile
        path: "/sys/class/power_supply/" + root.batteryName + "/status"
        preload: true
        printErrors: false
        onLoaded: {
            root.batteryStatus = text().trim();
        }
    }

    Timer {
        interval: 15000
        running: !root.useDaemon
        repeat: true
        onTriggered: {
            batCapFile.reload();
            batStatusFile.reload();
        }
    }

    // Detect backlight directory under /sys/class/backlight/
    Process {
        id: detectBacklight
        command: ["sh", "-c", "ls /sys/class/backlight/ 2>/dev/null | head -n1 || true"]
        running: !root.useDaemon
        stdout: StdioCollector {
            onStreamFinished: {
                const name = text.trim();
                if (name.length > 0) {
                    root.backlightName = name;
                    root.backlightPresent = true;
                    blMaxFile.reload();
                    blCurFile.reload();
                } else {
                    root.backlightPresent = false;
                }
            }
        }
    }

    FileView {
        id: blMaxFile
        path: "/sys/class/backlight/" + root.backlightName + "/max_brightness"
        preload: true
        printErrors: false
        onLoaded: {
            const v = parseInt(text().trim(), 10);
            if (!isNaN(v) && v > 0) {
                root.backlightMax = v;
                root.backlightPresent = true;
            }
        }
    }

    FileView {
        id: blCurFile
        path: "/sys/class/backlight/" + root.backlightName + "/brightness"
        preload: true
        printErrors: false
        onLoaded: {
            const v = parseInt(text().trim(), 10);
            if (!isNaN(v)) {
                root.backlightCur = v;
                root.backlightPresent = true;
            }
        }
    }

    Timer {
        interval: 1500
        running: root.backlightPresent && !root.useDaemon
        repeat: true
        onTriggered: blCurFile.reload()
    }

    // Instant backlight updates via kernel udev events
    Process {
        id: blUdevStream
        command: ["udevadm", "monitor", "--kernel", "--subsystem-match=backlight"]
        running: !root.useDaemon
        stdout: SplitParser {
            onRead: line => {
                if (line.indexOf("backlight") !== -1) {
                    blCurFile.reload();
                }
            }
        }
        onExited: (code, status) => {
            blReconnectTimer.restart();
        }
    }

    Timer {
        id: blReconnectTimer
        interval: 2000
        repeat: false
        onTriggered: blUdevStream.running = true
    }

    Process {
        id: brightnessStepProc
        onExited: (code, status) => {
            blCurFile.reload();
        }
    }

    function adjustBrightness(stepPct) {
        if (!root.backlightPresent)
            return;
        const nextPct = Math.max(0, Math.min(100, root.brightnessPercent + stepPct));
        if (root.useDaemon && root.daemonService.sendCommand({ cmd: "set_brightness", pct: nextPct }))
            return;
        brightnessStepProc.exec(["brightnessctl", "-d", root.backlightName, "set", nextPct + "%"]);
    }

    Process {
        id: volStepProc
        onExited: (code, status) => {
            wpctlQuery.running = true;
        }
    }

    Process {
        id: wifiScanProc
        stdout: StdioCollector {
            onStreamFinished: root.loadWifiNetworks(text)
        }
        onExited: (code, status) => {
            if (code !== 0)
                console.warn("SystemTray: nmcli Wi-Fi scan failed with exit code", code);
        }
    }

    Process {
        id: wifiProfilesProc
        command: [
            "sh", "-c",
            "nmcli -t -f UUID,TYPE connection show | while IFS=: read -r uuid type; do " +
            "case \"$type\" in *wireless*|wifi) ssid=$(nmcli -g 802-11-wireless.ssid connection show uuid \"$uuid\" 2>/dev/null); " +
            "name=$(nmcli -g connection.id connection show uuid \"$uuid\" 2>/dev/null); " +
            "printf '%s\\t%s\\t%s\\n' \"$name\" \"$uuid\" \"$ssid\";; esac; done"
        ]
        stdout: StdioCollector {
            onStreamFinished: root.loadWifiProfiles(text)
        }
        onExited: (code, status) => {
            if (code !== 0)
                console.warn("SystemTray: could not read saved Wi-Fi profiles");
        }
    }

    Process {
        id: wifiActiveProfileProc
        command: ["nmcli", "-t", "-e", "yes", "-f", "NAME,UUID,TYPE", "connection", "show", "--active"]
        stdout: StdioCollector {
            onStreamFinished: {
                const lines = text.trim().split(/\r?\n/);
                root.wifiActiveProfile = "";
                for (let i = 0; i < lines.length; i++) {
                    const fields = root.splitNmcliFields(lines[i]);
                    if (fields.length >= 3 && /wireless|wifi/i.test(fields[2])) {
                        root.wifiActiveProfile = fields[1];
                        break;
                    }
                }
            }
        }
    }

    Process {
        id: wifiRescanProc
        command: ["nmcli", "device", "wifi", "rescan"]
        onExited: (code, status) => {
            if (code !== 0) {
                console.warn("SystemTray: nmcli Wi-Fi rescan failed with exit code", code);
                return;
            }
            root.refreshWifi();
        }
    }

    Process {
        id: wifiConnectProc
        onExited: (code, status) => {
            if (code !== 0)
                console.warn("SystemTray: Wi-Fi connection failed with exit code", code);
            root.refreshWifi();
        }
    }

    Process {
        id: wifiRadioProc
        onExited: (code, status) => {
            if (code !== 0)
                console.warn("SystemTray: nmcli could not change Wi-Fi radio state");
            root.refreshWifi();
        }
    }

    function adjustVolume(delta) {
        const pct = Math.round(Math.abs(delta) * 100);
        const limit = root.shellConfig
            ? Number(root.shellConfig.getSetting("volumeLimit")) : 150;
        if (root.useDaemon && root.daemonService.sendCommand({
            cmd: "adjust_volume",
            delta: delta > 0 ? pct : -pct,
            limit: limit
        }))
            return;
        if (delta > 0) {
            volStepProc.exec([
                "wpctl", "set-volume", "-l", (limit / 100).toFixed(2),
                "@DEFAULT_AUDIO_SINK@", pct + "%+"
            ]);
        } else {
            volStepProc.exec(["wpctl", "set-volume", "@DEFAULT_AUDIO_SINK@", pct + "%-"]);
        }
    }

    function toggleMute() {
        if (root.useDaemon && root.daemonService.sendCommand({ cmd: "toggle_mute" }))
            return;
        volStepProc.exec(["wpctl", "set-mute", "@DEFAULT_AUDIO_SINK@", "toggle"]);
    }

    function adjustMicVolume(delta) {
        const pct = Math.round(Math.abs(delta) * 100);
        if (root.useDaemon && root.daemonService.sendCommand({
            cmd: "adjust_mic",
            delta: delta > 0 ? pct : -pct
        }))
            return;
        if (delta > 0) {
            micStepProc.exec(["wpctl", "set-volume", "-l", "1.0", "@DEFAULT_AUDIO_SOURCE@", pct + "%+"]);
        } else {
            micStepProc.exec(["wpctl", "set-volume", "@DEFAULT_AUDIO_SOURCE@", pct + "%-"]);
        }
    }

    function setMicVolumePercent(pct) {
        const clamped = Math.max(0, Math.min(100, Math.round(pct)));
        if (root.useDaemon && root.daemonService.sendCommand({ cmd: "set_mic", pct: clamped }))
            return;
        micStepProc.exec(["wpctl", "set-volume", "@DEFAULT_AUDIO_SOURCE@", clamped + "%"]);
    }

    function toggleMicMute() {
        if (root.useDaemon && root.daemonService.sendCommand({ cmd: "toggle_mic_mute" }))
            return;
        micStepProc.exec(["wpctl", "set-mute", "@DEFAULT_AUDIO_SOURCE@", "toggle"]);
    }

    function setDefaultAudioDevice(deviceId) {
        if (root.useDaemon && root.daemonService.sendCommand({ cmd: "set_default_audio", id: String(deviceId) }))
            return;
        audioDefaultProc.exec(["wpctl", "set-default", String(deviceId)]);
    }

    Process {
        id: micStepProc
        onExited: (code, status) => {
            micQuery.running = true;
        }
    }

    Process {
        id: audioDefaultProc
        onExited: (code, status) => {
            wpctlQuery.running = true;
            micQuery.running = true;
            root.refreshAudioDevices();
        }
    }

    Process {
        id: audioStatusProc
        command: ["wpctl", "status"]
        stdout: StdioCollector {
            onStreamFinished: root.parseWpctlAudio(text)
        }
    }

    Process {
        id: appVolumeQuery
        command: ["pactl", "-f", "json", "list", "sink-inputs"]
        stdout: StdioCollector {
            onStreamFinished: root.parseAppVolumes(text)
        }
        onExited: (code, status) => {
            if (code !== 0)
                console.warn("SystemTray: pactl could not list application audio streams");
        }
    }

    Timer {
        id: appVolumeRefreshTimer
        interval: 1800
        repeat: true
        running: root.audioMenuMode === "sink" && root.audioSinkPanelView === "apps"
        onTriggered: {
            if (!root.appVolumeDragging)
                root.refreshAppVolumes();
        }
    }

    // Read current sink volume via wpctl
    Process {
        id: wpctlQuery
        command: ["wpctl", "get-volume", "@DEFAULT_AUDIO_SINK@"]
        running: !root.useDaemon
        stdout: StdioCollector {
            onStreamFinished: {
                const m = text.match(/Volume:\s*([0-9.]+)/);
                if (m) {
                    root.wpctlVolume = Math.round(parseFloat(m[1]) * 100);
                }
                root.wpctlMuted = text.indexOf("[MUTED]") !== -1;
            }
        }
    }

    Process {
        id: micQuery
        command: ["wpctl", "get-volume", "@DEFAULT_AUDIO_SOURCE@"]
        running: !root.useDaemon
        stdout: StdioCollector {
            onStreamFinished: {
                const m = text.match(/Volume:\s*([0-9.]+)/);
                if (m) {
                    root.wpctlMicVolume = Math.round(parseFloat(m[1]) * 100);
                }
                root.wpctlMicMuted = text.indexOf("[MUTED]") !== -1;
            }
        }
    }

    // Event-driven PipeWire/PulseAudio volume listener
    Process {
        id: pactlStream
        command: ["pactl", "subscribe"]
        running: !root.useDaemon
        stdout: SplitParser {
            onRead: line => {
                if (line.indexOf("sink") !== -1 || line.indexOf("server") !== -1) {
                    wpctlQuery.running = true;
                }
                if (line.indexOf("source") !== -1 || line.indexOf("server") !== -1) {
                    micQuery.running = true;
                }
                if (root.audioMenuOpen && (line.indexOf("sink") !== -1
                        || line.indexOf("source") !== -1 || line.indexOf("server") !== -1)) {
                    root.refreshAudioDevices();
                }
                if (root.audioMenuMode === "sink" && root.audioSinkPanelView === "apps"
                        && line.indexOf("sink-input") !== -1
                        && !root.appVolumeDragging)
                    root.refreshAppVolumes();
            }
        }
        onExited: (code, status) => {
            pactlReconnectTimer.restart();
        }
    }

    Timer {
        id: pactlReconnectTimer
        interval: 2000
        repeat: false
        onTriggered: {
            wpctlQuery.running = true;
            micQuery.running = true;
            pactlStream.running = true;
        }
    }

    // Keyboard layouts via Niri IPC + event-stream
    Process {
        id: kbdQuery
        command: ["niri", "msg", "-j", "keyboard-layouts"]
        running: !root.useDaemon
        stdout: StdioCollector {
            onStreamFinished: {
                try {
                    const data = JSON.parse(text);
                    if (data && Array.isArray(data.names)) {
                        root.layoutNames = data.names;
                        root.currentLayoutIdx = data.current_idx || 0;
                    }
                } catch (e) {
                    console.warn("SystemTray: failed to parse keyboard layouts:", e);
                }
            }
        }
    }

    Process {
        id: kbdStream
        command: ["niri", "msg", "-j", "event-stream"]
        running: !root.useDaemon
        stdout: SplitParser {
            onRead: line => {
                if (line.indexOf("KeyboardLayout") === -1)
                    return;
                try {
                    const ev = JSON.parse(line);
                    if (ev.KeyboardLayoutsChanged && ev.KeyboardLayoutsChanged.keyboard_layouts) {
                        const kl = ev.KeyboardLayoutsChanged.keyboard_layouts;
                        if (Array.isArray(kl.names))
                            root.layoutNames = kl.names;
                        root.currentLayoutIdx = kl.current_idx || 0;
                    } else if (ev.KeyboardLayoutSwitched !== undefined) {
                        root.currentLayoutIdx = ev.KeyboardLayoutSwitched.idx || 0;
                    }
                } catch (e) {
                    // Ignore parse error
                }
            }
        }
        onExited: (code, status) => {
            kbdReconnectTimer.restart();
        }
    }

    Timer {
        id: kbdReconnectTimer
        interval: 1500
        repeat: false
        onTriggered: {
            kbdQuery.running = true;
            kbdStream.running = true;
        }
    }

    function batteryIcon(pct, status) {
        if (status === "Charging" || status === "Full")
            return String.fromCodePoint(0xf0084);
        if (pct >= 95) return String.fromCodePoint(0xf0079);
        if (pct >= 85) return String.fromCodePoint(0xf0082);
        if (pct >= 75) return String.fromCodePoint(0xf0081);
        if (pct >= 65) return String.fromCodePoint(0xf0080);
        if (pct >= 55) return String.fromCodePoint(0xf007f);
        if (pct >= 45) return String.fromCodePoint(0xf007e);
        if (pct >= 35) return String.fromCodePoint(0xf007d);
        if (pct >= 25) return String.fromCodePoint(0xf007c);
        if (pct >= 15) return String.fromCodePoint(0xf007b);
        return String.fromCodePoint(0xf007a);
    }

    function wifiIcon() {
        if (!Networking.wifiEnabled)
            return String.fromCodePoint(0xf05aa);
        if (!root.wifiConnected)
            return String.fromCodePoint(0xf092f);
        if (root.connectedWifi) {
            const s = root.connectedWifi.signalStrength;
            if (s >= 0.75) return String.fromCodePoint(0xf0928);
            if (s >= 0.50) return String.fromCodePoint(0xf0925);
            if (s >= 0.25) return String.fromCodePoint(0xf0922);
            return String.fromCodePoint(0xf091f);
        }
        return String.fromCodePoint(0xf05a9);
    }

    function volumeIcon() {
        if (root.volumeMuted || root.volumePercent <= 0)
            return String.fromCodePoint(0xf075f);
        if (root.volumePercent < 35)
            return String.fromCodePoint(0xf057f);
        if (root.volumePercent < 70)
            return String.fromCodePoint(0xf0580);
        return String.fromCodePoint(0xf057e);
    }

    function micIcon() {
        return root.micMuted ? String.fromCodePoint(0xf036d) : String.fromCodePoint(0xf036c);
    }

    component ArcDial: Item {
        id: dial
        property real level: 0.0
        property real animatedLevel: level
        property bool muted: false
        property string iconText: ""
        property string displayedIconText: iconText
        property real iconOpacity: 1.0
        property bool smoothIconTransitions: false
        property color iconColor: dial.muted ? root.mutedColor : root.textColor
        property bool activeHighlight: false
        property bool clickable: false
        property bool wheelEnabled: false
        property bool sunIcon: false
        property int acceptedButtons: Qt.LeftButton

        signal leftClicked()
        signal rightClicked()
        signal wheelStep(int direction)

        width: 28
        height: 28
        implicitWidth: visible ? 28 : 0
        implicitHeight: 28

        onAnimatedLevelChanged: arcCanvas.requestPaint()
        onMutedChanged: arcCanvas.requestPaint()
        onIconTextChanged: {
            if (dial.smoothIconTransitions)
                iconTransition.restart();
            else
                dial.displayedIconText = dial.iconText;
        }

        Behavior on animatedLevel {
            NumberAnimation {
                duration: 360
                easing.type: Easing.OutCubic
            }
        }

        SequentialAnimation {
            id: iconTransition
            NumberAnimation {
                target: dial
                property: "iconOpacity"
                to: 0
                duration: 90
                easing.type: Easing.InQuad
            }
            PropertyAction {
                target: dial
                property: "displayedIconText"
                value: dial.iconText
            }
            NumberAnimation {
                target: dial
                property: "iconOpacity"
                to: 1
                duration: 150
                easing.type: Easing.OutCubic
            }
        }

        Rectangle {
            anchors.fill: parent
            radius: 14
            color: Services.ShellConfig.accentWithAlpha(0.12)
            opacity: (dialMouse.containsMouse || dial.activeHighlight) ? 1.0 : 0.0
            Behavior on opacity { NumberAnimation { duration: 120 } }
        }

        Canvas {
            id: arcCanvas
            anchors.fill: parent
            onWidthChanged: requestPaint()
            onPaint: {
                const ctx = getContext("2d");
                ctx.clearRect(0, 0, width, height);
                const cx = width / 2;
                const cy = height / 2;
                const radius = (Math.min(width, height) - 5) / 2;
                const startAngle = 150 * Math.PI / 180;
                const fullSweep = 240 * Math.PI / 180;
                const endAngle = startAngle + fullSweep;

                ctx.lineWidth = 2.5;
                ctx.lineCap = "round";

                ctx.beginPath();
                ctx.strokeStyle = String(Services.ShellConfig.bgHover);
                ctx.arc(cx, cy, radius, startAngle, endAngle);
                ctx.stroke();

                const clamped = Math.max(0.0, Math.min(1.0, dial.animatedLevel));
                if (clamped > 0.01) {
                    ctx.beginPath();
                    ctx.strokeStyle = dial.muted
                        ? String(root.mutedColor) : String(Services.ShellConfig.accentColor);
                    ctx.arc(cx, cy, radius, startAngle, startAngle + fullSweep * clamped);
                    ctx.stroke();
                }
            }

            Connections {
                target: Services.ShellConfig
                function onAccentColorChanged() { arcCanvas.requestPaint(); }
                function onBgHoverChanged() { arcCanvas.requestPaint(); }
                function onThemePolarityChanged() { arcCanvas.requestPaint(); }
            }
        }

        Text {
            anchors.centerIn: parent
            text: dial.displayedIconText
            visible: !dial.sunIcon
            opacity: dial.iconOpacity
            color: dial.activeHighlight
                ? Services.ShellConfig.accentColor
                : dial.iconColor
            font.family: root.iconFontFamily
            font.pixelSize: 13
            Behavior on color { ColorAnimation { duration: 120 } }
        }

        Item {
            id: sunFillIcon
            anchors.fill: parent
            visible: dial.sunIcon

            Text {
                anchors.fill: parent
                text: dial.iconText
                horizontalAlignment: Text.AlignHCenter
                verticalAlignment: Text.AlignVCenter
                color: root.mutedColor
                font.family: root.iconFontFamily
                font.pixelSize: 14
            }

            Item {
                id: sunFillClip
                anchors.left: parent.left
                anchors.right: parent.right
                anchors.bottom: parent.bottom
                height: parent.height * Math.max(0, Math.min(1, dial.level))
                clip: true

                Behavior on height {
                    NumberAnimation {
                        duration: 260
                        easing.type: Easing.OutCubic
                    }
                }

                Text {
                    width: sunFillIcon.width
                    height: sunFillIcon.height
                    y: sunFillClip.height - height
                    text: dial.iconText
                    horizontalAlignment: Text.AlignHCenter
                    verticalAlignment: Text.AlignVCenter
                    color: Services.ShellConfig.accentColor
                    font.family: root.iconFontFamily
                    font.pixelSize: 14
                }
            }
        }

        MouseArea {
            id: dialMouse
            anchors.fill: parent
            hoverEnabled: true
            acceptedButtons: dial.clickable ? dial.acceptedButtons : Qt.NoButton
            cursorShape: (dial.clickable || dial.wheelEnabled)
                ? Qt.PointingHandCursor : Qt.ArrowCursor

            property real wheelAcc: 0
            Timer {
                id: dialWheelReset
                interval: 250
                repeat: false
                onTriggered: dialMouse.wheelAcc = 0
            }

            onClicked: mouse => {
                if (mouse.button === Qt.RightButton)
                    dial.rightClicked();
                else if (mouse.button === Qt.LeftButton)
                    dial.leftClicked();
            }

            onWheel: wheel => {
                if (!dial.wheelEnabled) {
                    wheel.accepted = false;
                    return;
                }
                const delta = wheel.angleDelta.y !== 0 ? wheel.angleDelta.y : wheel.pixelDelta.y;
                if (delta === 0)
                    return;

                wheelAcc += delta;
                dialWheelReset.restart();

                const threshold = wheel.angleDelta.y !== 0 ? 30 : 12;
                if (Math.abs(wheelAcc) >= threshold) {
                    dial.wheelStep(wheelAcc > 0 ? 1 : -1);
                    wheelAcc = 0;
                }
            }
        }
    }

    component ExpandableLabel: Item {
        id: exp
        property bool expanded: false
        property string text: ""
        property color color: root.textColor
        property int maxWidth: 100
        property int leftGap: 5

        implicitHeight: 20
        implicitWidth: expanded ? Math.min(labelText.implicitWidth, maxWidth) + leftGap : 0
        height: implicitHeight
        width: implicitWidth
        clip: true
        opacity: expanded ? 1.0 : 0.0

        Behavior on implicitWidth {
            NumberAnimation {
                duration: 180
                easing.type: Easing.OutCubic
            }
        }

        Behavior on opacity {
            NumberAnimation {
                duration: 160
            }
        }

        Text {
            id: labelText
            x: exp.leftGap
            anchors.verticalCenter: parent.verticalCenter
            text: exp.text
            color: exp.color
            font.family: root.fontFamily
            font.pixelSize: 12
            font.weight: Font.Medium
            elide: Text.ElideRight
            maximumLineCount: 1
            width: Math.min(implicitWidth, exp.maxWidth)
        }
    }

    component SystemPill: Item {
        id: pill
        default property alias content: innerContainer.data
        property int horizontalPadding: 10
        property bool expanded: true
        property bool circular: false
        property bool clickable: false
        property bool activeHighlight: false
        property bool wheelEnabled: false
        property alias acceptedButtons: pillMouse.acceptedButtons
        property bool pointerInside: pillMouse.containsMouse
        readonly property bool hovered: pointerInside || closeDelay.running

        property real padTotal: expanded ? horizontalPadding * 2 : 14

        Behavior on implicitWidth {
            NumberAnimation {
                duration: 200
                easing.type: Easing.OutCubic
            }
        }

        signal clicked(var mouse)
        signal wheelStep(int direction)

        implicitHeight: 28
        implicitWidth: circular ? 28 : Math.max(28, innerContainer.implicitWidth + padTotal)
        height: implicitHeight
        width: visible ? implicitWidth : 0

        onPointerInsideChanged: {
            if (pointerInside)
                closeDelay.stop();
            else
                closeDelay.restart();
        }

        Timer {
            id: closeDelay
            interval: 250
            repeat: false
        }

        Rectangle {
            id: bg
            anchors.fill: parent
            radius: height / 2
            color: root.surfaceColor
            visible: false
            layer.enabled: true
        }

        MultiEffect {
            anchors.fill: bg
            source: bg
            autoPaddingEnabled: true
            shadowEnabled: true
            shadowColor: "#80000000"
            shadowBlur: 0.45
            shadowVerticalOffset: 3
            shadowHorizontalOffset: 0
        }

        Rectangle {
            anchors.fill: parent
            radius: height / 2
            color: Services.ShellConfig.accentWithAlpha(0.0941)
            opacity: (pill.hovered || pill.activeHighlight) ? 1.0 : 0.0
            Behavior on opacity { NumberAnimation { duration: 120 } }
        }

        Item {
            id: innerContainer
            anchors.centerIn: parent
            implicitWidth: childrenRect.width
            implicitHeight: childrenRect.height
            width: implicitWidth
            height: implicitHeight
        }

        MouseArea {
            id: pillMouse
            anchors.fill: parent
            hoverEnabled: true
            acceptedButtons: pill.clickable ? Qt.LeftButton : Qt.NoButton
            cursorShape: (pill.clickable || pill.wheelEnabled) ? Qt.PointingHandCursor : Qt.ArrowCursor

            property real wheelAcc: 0
            Timer {
                id: wheelResetTimer
                interval: 250
                repeat: false
                onTriggered: pillMouse.wheelAcc = 0
            }

            onClicked: mouse => pill.clicked(mouse)
            onWheel: wheel => {
                if (!pill.wheelEnabled) {
                    wheel.accepted = false;
                    return;
                }
                const delta = wheel.angleDelta.y !== 0 ? wheel.angleDelta.y : wheel.pixelDelta.y;
                if (delta === 0)
                    return;

                wheelAcc += delta;
                wheelResetTimer.restart();

                const threshold = wheel.angleDelta.y !== 0 ? 30 : 12;
                if (Math.abs(wheelAcc) >= threshold) {
                    pill.wheelStep(wheelAcc > 0 ? 1 : -1);
                    wheelAcc = 0;
                }
            }
        }
    }

    Row {
        id: trayRow
        spacing: 6

        // 1. Keyboard layout (ES / EN)
        SystemPill {
            id: kbdPill
            visible: !root.shellConfig
                || Boolean(root.shellConfig.getSetting("showKeyboardLayout"))
            clickable: true
            onClicked: {
                if (!root.useDaemon || !root.daemonService.sendCommand({ cmd: "switch_layout" }))
                    Quickshell.execDetached(["niri", "msg", "action", "switch-layout", "next"]);
            }
            Row {
                spacing: 5
                Text {
                    anchors.verticalCenter: parent.verticalCenter
                    text: String.fromCodePoint(0xf030c)
                    color: root.textColor
                    font.family: root.iconFontFamily
                    font.pixelSize: 13
                }
                Text {
                    anchors.verticalCenter: parent.verticalCenter
                    text: root.layoutCode
                    color: root.textColor
                    font.family: root.fontFamily
                    font.pixelSize: 12
                    font.weight: Font.DemiBold
                }
            }
        }

        // 2. Unified Brightness / Volume / Mic arc dials pill
        Item {
            id: mediaControlsPill
            readonly property bool brightnessEnabled: root.backlightPresent
                && (!root.shellConfig
                    || Boolean(root.shellConfig.getSetting("showBrightness")))
            readonly property bool volumeEnabled: !root.shellConfig
                || Boolean(root.shellConfig.getSetting("showVolume"))
            readonly property bool anyVisible: brightnessEnabled || volumeEnabled
            visible: anyVisible
            height: 28
            implicitWidth: anyVisible ? Math.max(28, mediaControlsRow.implicitWidth + 8) : 0
            width: visible ? implicitWidth : 0

            Rectangle {
                anchors.fill: parent
                radius: height / 2
                color: Services.ShellConfig.bgPrimary
                border.width: 1
                border.color: Services.ShellConfig.borderSubtle
            }

            Row {
                id: mediaControlsRow
                anchors.centerIn: parent
                spacing: 4

                ArcDial {
                    id: brightDial
                    visible: mediaControlsPill.brightnessEnabled
                    wheelEnabled: true
                    level: root.brightnessPercent / 100.0
                    iconText: String.fromCodePoint(0xf00de)
                    sunIcon: true
                    onWheelStep: dir => root.adjustBrightness(dir * 5)
                }

                ArcDial {
                    id: volDial
                    visible: mediaControlsPill.volumeEnabled
                    clickable: true
                    wheelEnabled: true
                    acceptedButtons: Qt.LeftButton | Qt.RightButton
                    level: Math.min(1.0, root.volumePercent / 100.0)
                    muted: root.volumeMuted
                    activeHighlight: root.audioMenuMode === "sink"
                    iconText: root.volumeIcon()
                    onLeftClicked: root.toggleMute()
                    onRightClicked: {
                        const opening = root.audioMenuMode !== "sink";
                        root.closePopovers();
                        if (opening) {
                            root.audioMenuMode = "sink";
                            root.refreshAudioDevices();
                            root.audioSinkPanelView = "apps";
                            root.refreshAppVolumes();
                        }
                    }
                    onWheelStep: dir => root.adjustVolume(dir * 0.05)
                }

                ArcDial {
                    id: micDial
                    visible: true
                    clickable: true
                    wheelEnabled: true
                    acceptedButtons: Qt.LeftButton | Qt.RightButton
                    level: Math.min(1.0, root.micPercent / 100.0)
                    muted: root.micMuted
                    activeHighlight: root.audioMenuMode === "source"
                    iconText: root.micIcon()
                    onLeftClicked: root.toggleMicMute()
                    onRightClicked: {
                        const opening = root.audioMenuMode !== "source";
                        root.closePopovers();
                        if (opening) {
                            root.audioMenuMode = "source";
                            root.refreshAudioDevices();
                        }
                    }
                    onWheelStep: dir => root.adjustMicVolume(dir * 0.05)
                }
            }
        }

        // 4. Wi-Fi (icon only, shows network name on hover)
        SystemPill {
            id: wifiPill
            visible: !root.shellConfig
                || Boolean(root.shellConfig.getSetting("showWifi"))
            clickable: true
            acceptedButtons: Qt.LeftButton | Qt.RightButton
            expanded: wifiPill.hovered || root.wifiMenuOpen
            onClicked: {
                const opening = !root.wifiMenuOpen;
                root.closePopovers();
                root.wifiMenuOpen = opening;
                if (opening)
                    root.refreshWifi();
            }
            Row {
                spacing: 0
                Text {
                    anchors.verticalCenter: parent.verticalCenter
                    text: root.wifiIcon()
                    color: root.wifiMenuOpen ? root.accentColor : root.textColor
                    font.family: root.iconFontFamily
                    font.pixelSize: 13
                }
                ExpandableLabel {
                    anchors.verticalCenter: parent.verticalCenter
                    expanded: wifiPill.expanded
                    text: root.wifiLabel
                    color: root.wifiConnected ? root.textColor : root.mutedColor
                    maxWidth: 95
                }
            }
        }

        // 5. Bluetooth appears only while its adapter is powered
        SystemPill {
            id: bluetoothPill
            visible: root.bluetoothService !== null
                && (!root.shellConfig
                    || (Boolean(root.shellConfig.getSetting("showBluetooth"))
                        && (!Boolean(root.shellConfig.getSetting("hideBluetoothWhenOff"))
                            || root.bluetoothService.powered)))
            clickable: true
            expanded: bluetoothPill.hovered
            onClicked: {
                const opening = !root.bluetoothMenuOpen;
                root.closePopovers();
                root.bluetoothMenuOpen = opening;
                if (opening && root.bluetoothService)
                    root.bluetoothService.refresh();
            }
            Row {
                spacing: 0
                Text {
                    anchors.verticalCenter: parent.verticalCenter
                    text: String.fromCodePoint(0xf00af)
                    color: root.bluetoothService && root.bluetoothService.connectedDevices.length > 0
                        ? root.accentColor : root.textColor
                    font.family: root.iconFontFamily
                    font.pixelSize: 13
                }
                ExpandableLabel {
                    anchors.verticalCenter: parent.verticalCenter
                    expanded: bluetoothPill.expanded
                    text: root.bluetoothService && root.bluetoothService.connectedName.length > 0
                        ? root.bluetoothService.connectedName : "Bluetooth"
                    maxWidth: 105
                }
            }
        }

        // 6. Battery
        SystemPill {
            id: batPill
            visible: root.batteryPresent && (!root.shellConfig
                || Boolean(root.shellConfig.getSetting("showBattery")))
            clickable: true
            activeHighlight: root.batteryMenuOpen
            onClicked: {
                const opening = !root.batteryMenuOpen;
                root.closePopovers();
                root.batteryMenuOpen = opening;
                if (opening) {
                    root.refreshPowerProfile();
                    root.refreshBatteryCare();
                }
            }
            Row {
                spacing: 5
                Text {
                    anchors.verticalCenter: parent.verticalCenter
                    text: root.batteryIcon(root.batteryPercent, root.batteryStatus)
                    color: {
                        if (root.batteryStatus === "Charging" || root.batteryStatus === "Full")
                            return root.chargingColor;
                        if (root.batteryPercent <= 20)
                            return root.lowBatteryColor;
                        return root.textColor;
                    }
                    font.family: root.iconFontFamily
                    font.pixelSize: 13
                }
                Text {
                    anchors.verticalCenter: parent.verticalCenter
                    text: root.batteryPercent + "%"
                    color: root.textColor
                    font.family: root.fontFamily
                    font.pixelSize: 12
                    font.weight: Font.Medium
                }
            }
        }

        // 7. Power control button
        SystemPill {
            id: powerPill
            circular: true
            clickable: true
            onClicked: {
                root.closePopovers();
                root.powerMenuRequested();
            }
            Text {
                text: String.fromCodePoint(0xf0425)
                color: powerPill.hovered ? root.lowBatteryColor : root.textColor
                font.family: root.iconFontFamily
                font.pixelSize: 14

                Behavior on color {
                    ColorAnimation { duration: 120 }
                }
            }
        }

    }

    TrayPanels.WifiPanel {
        tray: root
        anchorItem: wifiPill
    }

    Components.NotchPopover {
        id: bluetoothPopup
        open: root.bluetoothMenuOpen && root.bluetoothService !== null && root.bluetoothService.powered
        parentWindow: root.parentWindow
        anchorItem: bluetoothPill
        isBottom: root.shellConfig && root.shellConfig.getSetting("barPosition") === "bottom"
        panelWidth: 306
        panelHeight: 338
        onCloseRequested: root.bluetoothMenuOpen = false

        ColumnLayout {
            anchors.fill: parent
            spacing: 10

            RowLayout {
                Layout.fillWidth: true
                spacing: 8

                Rectangle {
                    width: 28
                    height: 28
                    radius: 14
                    color: Services.ShellConfig.accentWithAlpha(0.16)

                    Text {
                        anchors.centerIn: parent
                        text: String.fromCodePoint(0xf00af)
                        color: root.accentColor
                        font.family: root.iconFontFamily
                        font.pixelSize: 15
                    }
                }

                ColumnLayout {
                    Layout.fillWidth: true
                    spacing: 1

                    Text {
                        text: "Bluetooth"
                        color: root.textColor
                        font.family: root.fontFamily
                        font.pixelSize: 13
                        font.weight: Font.Bold
                    }

                    Text {
                        Layout.fillWidth: true
                        text: root.bluetoothService && root.bluetoothService.connectedName.length > 0
                            ? "Conectado · " + root.bluetoothService.connectedName
                            : "Dispositivos disponibles"
                        color: root.mutedColor
                        font.family: root.fontFamily
                        font.pixelSize: 10
                        elide: Text.ElideRight
                    }
                }

                Rectangle {
                    height: 24
                    width: btScanLbl.implicitWidth + 14
                    radius: 12
                    color: Services.ShellConfig.accentWithAlpha(0.15)

                    Text {
                        id: btScanLbl
                        anchors.centerIn: parent
                        text: root.bluetoothService && root.bluetoothService.scanning ? "Buscando…" : "Buscar"
                        color: root.accentColor
                        font.family: root.fontFamily
                        font.pixelSize: 10
                        font.weight: Font.DemiBold
                    }

                    MouseArea {
                        anchors.fill: parent
                        enabled: root.bluetoothService !== null && !root.bluetoothService.scanning
                        cursorShape: enabled ? Qt.PointingHandCursor : Qt.ArrowCursor
                        onClicked: root.bluetoothService.scan()
                    }
                }

                Rectangle {
                    height: 24
                    width: btOffLbl.implicitWidth + 12
                    radius: 12
                    color: Services.ShellConfig.bgCard

                    Text {
                        id: btOffLbl
                        anchors.centerIn: parent
                        text: "Apagar"
                        color: root.mutedColor
                        font.family: root.fontFamily
                        font.pixelSize: 10
                    }

                    MouseArea {
                        anchors.fill: parent
                        cursorShape: Qt.PointingHandCursor
                        onClicked: {
                            if (root.bluetoothService)
                                root.bluetoothService.setPowered(false);
                        }
                    }
                }
            }

            ListView {
                id: bluetoothDeviceList
                Layout.fillWidth: true
                Layout.fillHeight: true
                clip: true
                spacing: 5
                model: root.bluetoothService ? root.bluetoothService.devices : []

                delegate: Rectangle {
                    id: bluetoothDeviceRow
                    required property var modelData
                    readonly property bool isConnected: root.bluetoothService
                        && root.bluetoothService.connectedDevices.some(
                            device => device.address === bluetoothDeviceRow.modelData.address)
                    width: bluetoothDeviceList.width
                    height: 38
                    radius: 10
                    color: bluetoothRowHover.containsMouse
                        ? Services.ShellConfig.accentWithAlpha(0.11)
                        : (isConnected ? Services.ShellConfig.bgCard : "transparent")
                    border.width: isConnected ? 1 : 0
                    border.color: Services.ShellConfig.accentWithAlpha(0.30)

                    RowLayout {
                        anchors.fill: parent
                        anchors.leftMargin: 10
                        anchors.rightMargin: 10
                        spacing: 8

                        Rectangle {
                            width: 6
                            height: 6
                            radius: 3
                            color: bluetoothDeviceRow.isConnected ? root.accentColor : root.mutedColor
                            opacity: bluetoothDeviceRow.isConnected ? 1.0 : 0.35
                        }

                        Text {
                            Layout.fillWidth: true
                            text: bluetoothDeviceRow.modelData.name
                            color: bluetoothDeviceRow.isConnected ? root.accentColor : root.textColor
                            font.family: root.fontFamily
                            font.pixelSize: 11
                            font.weight: bluetoothDeviceRow.isConnected ? Font.DemiBold : Font.Normal
                            elide: Text.ElideRight
                        }

                        Text {
                            text: bluetoothDeviceRow.isConnected ? "Desconectar" : "Conectar"
                            color: root.accentColor
                            font.family: root.fontFamily
                            font.pixelSize: 9
                            font.weight: Font.Medium
                        }
                    }

                    MouseArea {
                        id: bluetoothRowHover
                        anchors.fill: parent
                        hoverEnabled: true
                        cursorShape: Qt.PointingHandCursor
                        onClicked: {
                            if (root.bluetoothService)
                                root.bluetoothService.toggleDevice(bluetoothDeviceRow.modelData.address);
                        }
                    }
                }
            }
        }
    }

    TrayPanels.AudioPanel {
        tray: root
        anchorItem: mediaControlsPill
    }

    TrayPanels.BatteryPanel {
        tray: root
        anchorItem: batPill
    }


}
