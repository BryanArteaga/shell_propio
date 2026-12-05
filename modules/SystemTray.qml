import QtQuick
import QtQuick.Effects
import QtQuick.Layouts
import Quickshell
import Quickshell.Io
import Quickshell.Networking

Item {
    id: root

    property var parentWindow: null
    property var bluetoothService: null
    property bool powerMenuOpen: false
    property bool wifiMenuOpen: false
    property bool bluetoothMenuOpen: false
    property string pendingWifiSsid: ""
    property string wifiPassword: ""
    property var wifiNetworks: []
    property var wifiSavedProfiles: []
    property string wifiActiveProfile: ""
    property color surfaceColor: "#000000"
    property color textColor: "#cdd6f4"
    property color mutedColor: "#9aa0b0"
    property color accentColor: "#cba6f7"
    property color chargingColor: "#a6e3a1"
    property color lowBatteryColor: "#f38ba8"
    property string fontFamily: "Red Hat Text"
    property string iconFontFamily: "Symbols Nerd Font"

    readonly property Item keyboardInputItem: kbdPill
    readonly property Item brightnessInputItem: brightPill
    readonly property Item volumeInputItem: volPill
    readonly property Item wifiInputItem: wifiPill
    readonly property Item bluetoothInputItem: bluetoothPill
    readonly property Item powerInputItem: powerPill

    // --- Battery state (/sys/class/power_supply/) ---
    property string batteryName: "BAT0"
    property int batteryPercent: 0
    property string batteryStatus: "Unknown"
    property bool batteryPresent: false

    // --- Brightness state (/sys/class/backlight/) ---
    property string backlightName: "amdgpu_bl0"
    property int backlightCur: 0
    property int backlightMax: 1
    property bool backlightPresent: false
    readonly property int brightnessPercent: backlightMax > 0
        ? Math.max(0, Math.min(100, Math.round((backlightCur / backlightMax) * 100)))
        : 0

    // --- Volume state (wpctl + pactl subscribe) ---
    property int wpctlVolume: 0
    property bool wpctlMuted: false
    readonly property int volumePercent: wpctlVolume
    readonly property bool volumeMuted: wpctlMuted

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
        if (savedProfile && root.wifiPassword.length === 0) {
            wifiConnectProc.exec(["nmcli", "connection", "up", "uuid", savedProfile.uuid]);
        } else {
            const args = ["nmcli", "device", "wifi", "connect", ssid];
            if (root.wifiPassword.length > 0)
                args.push("password", root.wifiPassword);
            wifiConnectProc.exec(args);
        }
        root.pendingWifiSsid = "";
        root.wifiPassword = "";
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
        wifiConnectProc.exec(root.wifiActiveProfile.length > 0
            ? ["nmcli", "connection", "down", "uuid", profile]
            : ["nmcli", "connection", "down", "id", profile]);
    }

    function setVolumePercent(value) {
        const pct = Math.max(0, Math.min(150, Math.round(value)));
        volStepProc.exec(["wpctl", "set-volume", "-l", "1.5", "@DEFAULT_AUDIO_SINK@", (pct / 100).toFixed(2)]);
    }

    function setBrightnessPercent(value) {
        if (!root.backlightPresent)
            return;
        const pct = Math.max(0, Math.min(100, Math.round(value)));
        brightnessStepProc.exec(["brightnessctl", "-d", root.backlightName, "set", pct + "%"]);
    }

    function refreshWifi() {
        wifiScanProc.exec(["nmcli", "-t", "-e", "yes", "-f", "IN-USE,SSID,SIGNAL,SECURITY",
            "device", "wifi", "list"]);
        wifiProfilesProc.running = true;
        wifiActiveProfileProc.running = true;
    }

    function scanWifi() {
        wifiRescanProc.running = true;
    }

    function toggleWifiRadio() {
        wifiRadioProc.exec(["nmcli", "radio", "wifi", Networking.wifiEnabled ? "off" : "on"]);
    }

    function closePopovers() {
        root.wifiMenuOpen = false;
        root.bluetoothMenuOpen = false;
        root.powerMenuOpen = false;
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

    // Detect battery directory under /sys/class/power_supply/
    Process {
        id: detectBattery
        command: ["sh", "-c", "ls /sys/class/power_supply/ 2>/dev/null | grep -m1 '^BAT' || true"]
        running: true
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
        running: true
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
        running: true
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
        running: root.backlightPresent
        repeat: true
        onTriggered: blCurFile.reload()
    }

    // Instant backlight updates via kernel udev events
    Process {
        id: blUdevStream
        command: ["udevadm", "monitor", "--kernel", "--subsystem-match=backlight"]
        running: true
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
        if (delta > 0) {
            volStepProc.exec(["wpctl", "set-volume", "-l", "1.5", "@DEFAULT_AUDIO_SINK@", pct + "%+"]);
        } else {
            volStepProc.exec(["wpctl", "set-volume", "@DEFAULT_AUDIO_SINK@", pct + "%-"]);
        }
    }

    function toggleMute() {
        volStepProc.exec(["wpctl", "set-mute", "@DEFAULT_AUDIO_SINK@", "toggle"]);
    }

    // Read current sink volume via wpctl
    Process {
        id: wpctlQuery
        command: ["wpctl", "get-volume", "@DEFAULT_AUDIO_SINK@"]
        running: true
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

    // Event-driven PipeWire/PulseAudio volume listener
    Process {
        id: pactlStream
        command: ["pactl", "subscribe"]
        running: true
        stdout: SplitParser {
            onRead: line => {
                if (line.indexOf("sink") !== -1 || line.indexOf("server") !== -1) {
                    wpctlQuery.running = true;
                }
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
            pactlStream.running = true;
        }
    }

    // Keyboard layouts via Niri IPC + event-stream
    Process {
        id: kbdQuery
        command: ["niri", "msg", "-j", "keyboard-layouts"]
        running: true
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
        running: true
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

    function brightnessIcon() {
        if (root.brightnessPercent < 35)
            return String.fromCodePoint(0xf00de);
        if (root.brightnessPercent < 70)
            return String.fromCodePoint(0xf00df);
        return String.fromCodePoint(0xf00e0);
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
        width: implicitWidth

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
            color: "#18ffffff"
            opacity: pill.hovered ? 1.0 : 0.0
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
            clickable: true
            onClicked: {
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

        // 2. Brightness (icon only, expands on hover or value change)
        SystemPill {
            id: brightPill
            visible: root.backlightPresent
            wheelEnabled: true
            expanded: brightPill.hovered
            onWheelStep: dir => root.adjustBrightness(dir * 5)
            Row {
                spacing: 0
                Text {
                    anchors.verticalCenter: parent.verticalCenter
                    text: root.brightnessIcon()
                    color: root.textColor
                    font.family: root.iconFontFamily
                    font.pixelSize: 13
                }
                ExpandableLabel {
                    anchors.verticalCenter: parent.verticalCenter
                    expanded: brightPill.expanded
                    text: root.brightnessPercent + "%"
                    maxWidth: 44
                }
            }
        }

        // 3. Volume (icon only, expands on hover or value change)
        SystemPill {
            id: volPill
            clickable: true
            wheelEnabled: true
            expanded: volPill.hovered
            onClicked: root.toggleMute()
            onWheelStep: dir => root.adjustVolume(dir * 0.05)
            Row {
                spacing: 0
                Text {
                    anchors.verticalCenter: parent.verticalCenter
                    text: root.volumeIcon()
                    color: root.textColor
                    font.family: root.iconFontFamily
                    font.pixelSize: 13
                }
                ExpandableLabel {
                    anchors.verticalCenter: parent.verticalCenter
                    expanded: volPill.expanded
                    text: root.volumeMuted ? "Mute" : (root.volumePercent + "%")
                    color: root.volumeMuted ? root.mutedColor : root.textColor
                    maxWidth: 48
                }
            }
        }

        // 4. Wi-Fi (icon only, shows network name on hover)
        SystemPill {
            id: wifiPill
            clickable: true
            expanded: wifiPill.hovered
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
            visible: root.bluetoothService !== null && root.bluetoothService.powered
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
            visible: root.batteryPresent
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
                const opening = !root.powerMenuOpen;
                root.closePopovers();
                root.powerMenuOpen = opening;
            }
            Text {
                text: String.fromCodePoint(0xf0425)
                color: (root.powerMenuOpen || powerPill.hovered) ? root.lowBatteryColor : root.textColor
                font.family: root.iconFontFamily
                font.pixelSize: 14

                Behavior on color {
                    ColorAnimation { duration: 120 }
                }
            }
        }

    }

    PopupWindow {
        id: wifiPopup
        visible: root.wifiMenuOpen && root.parentWindow !== null
        color: "transparent"
        grabFocus: true
        onClosed: root.wifiMenuOpen = false
        mask: Region {
            Region {
                item: wifiCard
                radius: 20
            }
        }

        anchor.window: root.parentWindow
        anchor.item: wifiPill
        anchor.edges: Edges.Bottom | Edges.Right
        anchor.gravity: Edges.Bottom | Edges.Left
        anchor.adjustment: PopupAdjustment.Slide
        anchor.margins.top: 8

        implicitWidth: 344
        implicitHeight: 398

        Item {
            anchors.fill: parent
            focus: true
            Keys.onEscapePressed: root.wifiMenuOpen = false

            Rectangle {
                id: wifiCard
                anchors {
                    fill: parent
                    leftMargin: 8
                    rightMargin: 8
                    topMargin: 4
                    bottomMargin: 12
                }
                radius: 20
                color: "#000000"
                border.width: 1
                border.color: "#1a1b26"
                visible: false
                layer.enabled: true
            }

            MultiEffect {
                anchors.fill: wifiCard
                source: wifiCard
                autoPaddingEnabled: true
                shadowEnabled: true
                shadowColor: "#99000000"
                shadowBlur: 0.5
                shadowVerticalOffset: 4
                shadowHorizontalOffset: 0
            }

            ColumnLayout {
                anchors {
                    fill: wifiCard
                    margins: 14
                }
                spacing: 8

                RowLayout {
                    Layout.fillWidth: true
                    Layout.preferredHeight: 28
                    spacing: 8

                    Text {
                        Layout.fillWidth: true
                        text: "Wi-Fi"
                        color: root.textColor
                        font.family: root.fontFamily
                        font.pixelSize: 14
                        font.weight: Font.DemiBold
                    }

                    Text {
                        text: Networking.wifiEnabled ? "Apagar" : "Encender"
                        color: root.accentColor
                        font.family: root.fontFamily
                        font.pixelSize: 10
                        MouseArea {
                            anchors.fill: parent
                            anchors.margins: -5
                            cursorShape: Qt.PointingHandCursor
                            onClicked: root.toggleWifiRadio()
                        }
                    }

                    Text {
                        text: "Escanear"
                        color: root.textColor
                        font.family: root.fontFamily
                        font.pixelSize: 10
                        MouseArea {
                            anchors.fill: parent
                            anchors.margins: -5
                            cursorShape: Qt.PointingHandCursor
                            onClicked: root.scanWifi()
                        }
                    }
                }

                Text {
                    Layout.fillWidth: true
                    text: root.wifiConnected ? root.wifiLabel : "Selecciona una red"
                    color: root.wifiConnected ? root.accentColor : root.mutedColor
                    font.family: root.fontFamily
                    font.pixelSize: 10
                    elide: Text.ElideRight
                }

                ListView {
                    id: wifiNetworkList
                    Layout.fillWidth: true
                    Layout.fillHeight: true
                    clip: true
                    spacing: 4
                    model: root.wifiNetworks

                    delegate: Rectangle {
                        id: wifiNetworkRow
                        required property var modelData
                        width: wifiNetworkList.width
                        height: 36
                        radius: 9
                        color: wifiRowHover.containsMouse ? "#18ffffff" : "transparent"

                        RowLayout {
                            anchors.fill: parent
                            anchors.leftMargin: 8
                            anchors.rightMargin: 8
                            spacing: 7

                            Text {
                                Layout.preferredWidth: 14
                                text: wifiNetworkRow.modelData.active ? "✓" : ""
                                color: root.accentColor
                                font.pixelSize: 12
                                horizontalAlignment: Text.AlignHCenter
                            }

                            ColumnLayout {
                                Layout.fillWidth: true
                                spacing: 1
                                Text {
                                    Layout.fillWidth: true
                                    text: wifiNetworkRow.modelData.ssid
                                    color: root.textColor
                                    font.family: root.fontFamily
                                    font.pixelSize: 10
                                    font.weight: wifiNetworkRow.modelData.active ? Font.DemiBold : Font.Normal
                                    elide: Text.ElideRight
                                }
                                Text {
                                    Layout.fillWidth: true
                                    text: wifiNetworkRow.modelData.signal + "%"
                                        + (wifiNetworkRow.modelData.security.length > 0
                                            ? " · " + wifiNetworkRow.modelData.security : " · Abierta")
                                        + (wifiNetworkRow.modelData.saved ? " · Guardada" : "")
                                    color: root.mutedColor
                                    font.family: root.fontFamily
                                    font.pixelSize: 8
                                    elide: Text.ElideRight
                                }
                            }

                            Text {
                                text: wifiNetworkRow.modelData.active ? "Desconectar" : "Conectar"
                                color: wifiNetworkRow.modelData.active ? root.mutedColor : root.accentColor
                                font.family: root.fontFamily
                                font.pixelSize: 9
                            }
                        }

                        MouseArea {
                            id: wifiRowHover
                            anchors.fill: parent
                            hoverEnabled: true
                            cursorShape: Qt.PointingHandCursor
                            onClicked: {
                                if (wifiNetworkRow.modelData.active)
                                    root.disconnectWifi();
                                else
                                    root.requestWifiConnection(wifiNetworkRow.modelData);
                            }
                        }
                    }
                }

                ColumnLayout {
                    Layout.fillWidth: true
                    spacing: 5
                    visible: root.pendingWifiSsid.length > 0

                    Text {
                        text: "Contraseña · " + root.pendingWifiSsid
                        color: root.mutedColor
                        font.family: root.fontFamily
                        font.pixelSize: 9
                        elide: Text.ElideRight
                    }

                    RowLayout {
                        Layout.fillWidth: true
                        spacing: 8

                        TextInput {
                            Layout.fillWidth: true
                            Layout.preferredHeight: 28
                            leftPadding: 8
                            verticalAlignment: TextInput.AlignVCenter
                            echoMode: TextInput.Password
                            text: root.wifiPassword
                            onTextChanged: root.wifiPassword = text
                            color: root.textColor
                            font.family: root.fontFamily
                            font.pixelSize: 10
                            Rectangle {
                                anchors.fill: parent
                                z: -1
                                radius: 8
                                color: "#0d0e14"
                                border.width: 1
                                border.color: "#1a1b26"
                            }
                        }

                        Text {
                            text: "Conectar"
                            color: root.accentColor
                            font.family: root.fontFamily
                            font.pixelSize: 10
                            MouseArea {
                                anchors.fill: parent
                                anchors.margins: -5
                                cursorShape: Qt.PointingHandCursor
                                onClicked: root.connectWifi(root.pendingWifiSsid)
                            }
                        }

                        Text {
                            text: "Cancelar"
                            color: root.mutedColor
                            font.family: root.fontFamily
                            font.pixelSize: 9
                            MouseArea {
                                anchors.fill: parent
                                anchors.margins: -5
                                cursorShape: Qt.PointingHandCursor
                                onClicked: {
                                    root.pendingWifiSsid = "";
                                    root.wifiPassword = "";
                                }
                            }
                        }
                    }
                }
            }
        }
    }

    PopupWindow {
        id: bluetoothPopup
        visible: root.bluetoothMenuOpen && root.parentWindow !== null
            && root.bluetoothService !== null && root.bluetoothService.powered
        color: "transparent"
        grabFocus: true
        onClosed: root.bluetoothMenuOpen = false
        mask: Region {
            Region {
                item: bluetoothCard
                radius: 20
            }
        }

        anchor.window: root.parentWindow
        anchor.item: bluetoothPill
        anchor.edges: Edges.Bottom | Edges.Right
        anchor.gravity: Edges.Bottom | Edges.Left
        anchor.adjustment: PopupAdjustment.Slide
        anchor.margins.top: 8

        implicitWidth: 318
        implicitHeight: 364

        Item {
            anchors.fill: parent
            focus: true
            Keys.onEscapePressed: root.bluetoothMenuOpen = false

            Rectangle {
                id: bluetoothCard
                anchors {
                    fill: parent
                    leftMargin: 8
                    rightMargin: 8
                    topMargin: 4
                    bottomMargin: 12
                }
                radius: 20
                color: "#000000"
                border.width: 1
                border.color: "#1a1b26"
                visible: false
                layer.enabled: true
            }

            MultiEffect {
                anchors.fill: bluetoothCard
                source: bluetoothCard
                autoPaddingEnabled: true
                shadowEnabled: true
                shadowColor: "#99000000"
                shadowBlur: 0.5
                shadowVerticalOffset: 4
                shadowHorizontalOffset: 0
            }

            ColumnLayout {
                anchors {
                    fill: bluetoothCard
                    margins: 14
                }
                spacing: 8

                RowLayout {
                    Layout.fillWidth: true
                    Layout.preferredHeight: 28
                    spacing: 10

                    Text {
                        Layout.fillWidth: true
                        text: "Bluetooth"
                        color: root.textColor
                        font.family: root.fontFamily
                        font.pixelSize: 14
                        font.weight: Font.DemiBold
                    }

                    Text {
                        text: "Apagar"
                        color: root.mutedColor
                        font.family: root.fontFamily
                        font.pixelSize: 10
                        MouseArea {
                            anchors.fill: parent
                            anchors.margins: -5
                            cursorShape: Qt.PointingHandCursor
                            onClicked: {
                                if (root.bluetoothService)
                                    root.bluetoothService.setPowered(false);
                            }
                        }
                    }

                    Text {
                        text: root.bluetoothService && root.bluetoothService.scanning
                            ? "Buscando…" : "Buscar"
                        color: root.accentColor
                        font.family: root.fontFamily
                        font.pixelSize: 10
                        MouseArea {
                            anchors.fill: parent
                            anchors.margins: -5
                            enabled: root.bluetoothService !== null
                                && !root.bluetoothService.scanning
                            cursorShape: enabled ? Qt.PointingHandCursor : Qt.ArrowCursor
                            onClicked: root.bluetoothService.scan()
                        }
                    }
                }

                Text {
                    Layout.fillWidth: true
                    text: root.bluetoothService && root.bluetoothService.connectedName.length > 0
                        ? "Conectado · " + root.bluetoothService.connectedName
                        : "Dispositivos emparejados o disponibles"
                    color: root.mutedColor
                    font.family: root.fontFamily
                    font.pixelSize: 9
                    elide: Text.ElideRight
                }

                ListView {
                    id: bluetoothDeviceList
                    Layout.fillWidth: true
                    Layout.fillHeight: true
                    clip: true
                    spacing: 4
                    model: root.bluetoothService ? root.bluetoothService.devices : []

                    delegate: Rectangle {
                        id: bluetoothDeviceRow
                        required property var modelData
                        width: bluetoothDeviceList.width
                        height: 36
                        radius: 9
                        color: bluetoothRowHover.containsMouse ? "#18ffffff" : "transparent"

                        RowLayout {
                            anchors.fill: parent
                            anchors.leftMargin: 8
                            anchors.rightMargin: 8
                            spacing: 8

                            Text {
                                Layout.fillWidth: true
                                text: bluetoothDeviceRow.modelData.name
                                color: root.textColor
                                font.family: root.fontFamily
                                font.pixelSize: 10
                                elide: Text.ElideRight
                            }

                            Text {
                                text: root.bluetoothService
                                    && root.bluetoothService.connectedDevices.some(
                                        device => device.address === bluetoothDeviceRow.modelData.address)
                                    ? "Desconectar" : "Conectar"
                                color: root.accentColor
                                font.family: root.fontFamily
                                font.pixelSize: 9
                            }
                        }

                        MouseArea {
                            id: bluetoothRowHover
                            anchors.fill: parent
                            hoverEnabled: true
                            cursorShape: Qt.PointingHandCursor
                            onClicked: {
                                if (root.bluetoothService)
                                    root.bluetoothService.toggleDevice(
                                        bluetoothDeviceRow.modelData.address);
                            }
                        }
                    }
                }
            }
        }
    }

    PopupWindow {
        id: powerPopup
        visible: root.powerMenuOpen && root.parentWindow !== null
        color: "transparent"
        grabFocus: true
        onClosed: root.powerMenuOpen = false
        mask: Region {
            Region {
                item: menuBg
                radius: 14
            }
        }

        anchor.window: root.parentWindow
        anchor.item: powerPill
        anchor.edges: Edges.Bottom | Edges.Right
        anchor.gravity: Edges.Bottom | Edges.Left
        anchor.adjustment: PopupAdjustment.Slide
        anchor.margins.top: 8

        implicitWidth: 176
        implicitHeight: powerMenuCol.implicitHeight + 28

        Item {
            anchors.fill: parent
            focus: true
            Keys.onEscapePressed: root.powerMenuOpen = false

            Rectangle {
                id: menuBg
                anchors {
                    fill: parent
                    leftMargin: 8
                    rightMargin: 8
                    topMargin: 4
                    bottomMargin: 12
                }
                radius: 14
                color: root.surfaceColor
                border.width: 1
                border.color: "#1effffff"
                visible: false
                layer.enabled: true
            }

            MultiEffect {
                anchors.fill: menuBg
                source: menuBg
                autoPaddingEnabled: true
                shadowEnabled: true
                shadowColor: "#99000000"
                shadowBlur: 0.5
                shadowVerticalOffset: 4
                shadowHorizontalOffset: 0
            }

            Column {
                id: powerMenuCol
                anchors {
                    top: menuBg.top
                    left: menuBg.left
                    right: menuBg.right
                    margins: 6
                }
                spacing: 2

                Repeater {
                    model: [
                        { label: "Apagar", icon: 0xf0425, accent: "#f38ba8", cmd: ["loginctl", "poweroff"] },
                        { label: "Reiniciar", icon: 0xf0709, accent: "#fab387", cmd: ["loginctl", "reboot"] },
                        { label: "Suspender", icon: 0xf04b2, accent: "#cba6f7", cmd: ["loginctl", "suspend"] },
                        { label: "Cerrar sesión", icon: 0xf0343, accent: "#89b4fa", cmd: ["niri", "msg", "action", "quit", "--skip-confirmation"] }
                    ]

                    delegate: Rectangle {
                        id: menuItem
                        required property var modelData
                        width: powerMenuCol.width
                        height: 30
                        radius: 9
                        color: itemMouse.containsMouse ? "#18ffffff" : "transparent"

                        Behavior on color { ColorAnimation { duration: 100 } }

                        Row {
                            anchors {
                                verticalCenter: parent.verticalCenter
                                left: parent.left
                                leftMargin: 10
                            }
                            spacing: 9

                            Text {
                                anchors.verticalCenter: parent.verticalCenter
                                text: String.fromCodePoint(menuItem.modelData.icon)
                                color: itemMouse.containsMouse ? menuItem.modelData.accent : root.textColor
                                font.family: root.iconFontFamily
                                font.pixelSize: 14

                                Behavior on color { ColorAnimation { duration: 100 } }
                            }

                            Text {
                                anchors.verticalCenter: parent.verticalCenter
                                text: menuItem.modelData.label
                                color: root.textColor
                                font.family: root.fontFamily
                                font.pixelSize: 12
                                font.weight: Font.Medium
                            }
                        }

                        MouseArea {
                            id: itemMouse
                            anchors.fill: parent
                            hoverEnabled: true
                            cursorShape: Qt.PointingHandCursor
                            onClicked: {
                                root.powerMenuOpen = false;
                                Quickshell.execDetached(menuItem.modelData.cmd);
                            }
                        }


                    }
                }
            }
        }
    }
}
