import QtQuick
import Quickshell
import Quickshell.Io

Item {
    id: root

    property var daemonService: null
    readonly property bool useDaemon: root.daemonService !== null && root.daemonService.connected
    property bool active: false
    property string kind: "progress"
    property string icon: ""
    property string label: ""
    property int value: 0
    property bool isMuted: false
    property bool statusEnabled: false
    property bool enabled: true
    property int timeoutMs: 1500
    property int maxVolume: 150

    property string _capsLockBrightnessPath: ""
    property bool _capsLockInitialized: false
    property bool _lastCapsLockEnabled: false
    property bool _cameraInitialized: false
    property bool _lastCameraEnabled: false
    property double _lastCameraEventAt: 0

    // Internal volume & brightness tracking
    property bool _volInitialized: false
    property int _lastVolume: -1
    property bool _lastMuted: false

    property bool _micInitialized: false
    property int _lastMicVolume: -1
    property bool _lastMicMuted: false

    property bool _blInitialized: false
    property string _backlightName: "amdgpu_bl0"
    property int _backlightCur: 0
    property int _backlightMax: 1
    property int _lastBrightness: -1
    property bool _backlightPresent: false

    signal osdTriggered(string icon, int value, bool isMuted)

    function volumeIconFor(pct, muted) {
        if (muted || pct <= 0)
            return String.fromCodePoint(0xf075f);
        if (pct < 35)
            return String.fromCodePoint(0xf057f);
        if (pct < 70)
            return String.fromCodePoint(0xf0580);
        return String.fromCodePoint(0xf057e);
    }

    function micIconFor(muted) {
        return muted ? String.fromCodePoint(0xf036d) : String.fromCodePoint(0xf036c);
    }

    function brightnessIconFor(pct) {
        if (pct < 35)
            return String.fromCodePoint(0xf00de);
        if (pct < 70)
            return String.fromCodePoint(0xf00df);
        return String.fromCodePoint(0xf00e0);
    }

    function triggerOsd(osdIcon, osdValue, muted) {
        if (!root.enabled)
            return;
        root.kind = "progress";
        root.icon = osdIcon;
        root.label = "";
        root.value = osdValue;
        root.isMuted = muted;
        root.statusEnabled = !muted;
        root.active = true;
        hideTimer.restart();
        root.osdTriggered(osdIcon, osdValue, muted);
    }

    function triggerStatus(osdKind, osdIcon, osdLabel, enabled) {
        if (!root.enabled)
            return;
        root.kind = osdKind;
        root.icon = osdIcon;
        root.label = osdLabel;
        root.value = enabled ? 100 : 0;
        root.isMuted = !enabled;
        root.statusEnabled = enabled;
        root.active = true;
        hideTimer.restart();
    }

    function showCapsLock(enabled) {
        triggerStatus("capslock",
            enabled ? "󰪛" : "󰌌",
            enabled ? "Bloq Mayús · Activado" : "Bloq Mayús · Desactivado",
            enabled);
    }

    function showCamera(enabled) {
        const now = Date.now();
        if (root._cameraInitialized && root._lastCameraEnabled === enabled
                && now - root._lastCameraEventAt < 1000)
            return;
        root._cameraInitialized = true;
        root._lastCameraEnabled = enabled;
        root._lastCameraEventAt = now;
        triggerStatus("camera",
            enabled ? "󰄀" : "󰗟",
            enabled ? "Cámara · Activada" : "Cámara · Desactivada",
            enabled);
    }

    function showTouchpad(enabled) {
        triggerStatus("touchpad",
            enabled ? "󰟸" : "󰤳",
            enabled ? "Touchpad · Activado" : "Touchpad · Desactivado",
            enabled);
    }

    function handleCapsLockReading(text) {
        const value = String(text).trim();
        if (value !== "0" && value !== "1")
            return;
        const enabled = value === "1";
        if (!root._capsLockInitialized) {
            root._capsLockInitialized = true;
            root._lastCapsLockEnabled = enabled;
            if (root.enabled)
                capsLockEventStream.running = true;
            return;
        }
        if (enabled === root._lastCapsLockEnabled)
            return;
        root._lastCapsLockEnabled = enabled;
        root.showCapsLock(enabled);
    }

    function handleCameraUdevEvent(line) {
        const match = String(line).match(/\b(add|remove)\b.*\(video4linux\)/i);
        if (match)
            root.showCamera(match[1].toLowerCase() === "add");
    }

    function toggleTouchpad() {
        if (touchpadToggleProcess.running) {
            console.warn("OsdService: touchpad toggle is already running");
            return;
        }
        touchpadToggleProcess.running = true;
    }

    onEnabledChanged: {
        if (root.enabled) {
            if (root._capsLockBrightnessPath.length === 0)
                capsLockLedDetect.running = true;
            else if (root._capsLockInitialized)
                capsLockEventStream.running = true;
        } else {
            capsLockEventStream.running = false;
        }
    }

    Component.onCompleted: {
        if (root.enabled)
            capsLockLedDetect.running = true;
    }

    Timer {
        id: hideTimer
        interval: root.kind === "progress"
            ? Math.max(500, root.timeoutMs) : 1800
        repeat: false
        onTriggered: root.active = false
    }

    Process {
        id: capsLockLedDetect
        command: [
            "sh", "-c",
            "for led in /sys/class/leds/*::capslock/brightness; do " +
            "[ -r \"$led\" ] && { printf '%s\\n' \"$led\"; exit 0; }; done; exit 1"
        ]
        stdout: StdioCollector {
            onStreamFinished: {
                const path = text.trim();
                if (path.length > 0)
                    root._capsLockBrightnessPath = path;
            }
        }
        onExited: (code, status) => {
            if (code !== 0 && root.enabled)
                capsLockLedDetectReconnectTimer.restart();
        }
    }

    FileView {
        id: capsLockReader
        path: root._capsLockBrightnessPath.length > 0
            ? root._capsLockBrightnessPath : "/dev/null"
        watchChanges: true
        preload: true
        printErrors: false
        onLoaded: root.handleCapsLockReading(text())
        onFileChanged: reload()
    }

    Timer {
        interval: 250
        running: root.enabled && root._capsLockBrightnessPath.length > 0
        repeat: true
        onTriggered: capsLockReader.reload()
    }

    Process {
        id: capsLockEventStream
        command: ["udevadm", "monitor", "--subsystem-match=leds"]
        stdout: SplitParser {
            onRead: line => {
                if (/caps[_-]?lock/i.test(line))
                    capsLockDebounce.restart();
            }
        }
        onExited: (code, status) => capsLockReconnectTimer.restart()
    }

    Timer {
        id: capsLockDebounce
        interval: 60
        repeat: false
        onTriggered: capsLockReader.reload()
    }

    Timer {
        id: capsLockLedDetectReconnectTimer
        interval: 2000
        repeat: false
        onTriggered: {
            if (root.enabled && root._capsLockBrightnessPath.length === 0)
                capsLockLedDetect.running = true;
        }
    }

    Timer {
        id: capsLockReconnectTimer
        interval: 2000
        repeat: false
        onTriggered: {
            if (root.enabled)
                capsLockEventStream.running = true;
        }
    }

    Process {
        id: cameraEventStream
        command: ["udevadm", "monitor", "--udev", "--subsystem-match=video4linux"]
        running: root.enabled
        stdout: SplitParser {
            onRead: line => root.handleCameraUdevEvent(line)
        }
        onExited: (code, status) => cameraReconnectTimer.restart()
    }

    Timer {
        id: cameraReconnectTimer
        interval: 2000
        repeat: false
        onTriggered: {
            if (root.enabled)
                cameraEventStream.running = true;
        }
    }

    Process {
        id: touchpadToggleProcess
        command: [
            "/bin/sh",
            Quickshell.env("HOME") + "/.local/bin/touchpad-toggle.sh"
        ]
        onExited: (code, status) => {
            if (code !== 0) {
                console.warn("OsdService: touchpad toggle failed with exit code", code);
            }
        }
    }

    Connections {
        target: root.daemonService
        function onAudioUpdated(volume, muted, micVolume, micMuted) {
            const pct = Math.max(0, Math.min(root.maxVolume, volume));
            if (!root._volInitialized) {
                root._lastVolume = pct;
                root._lastMuted = muted;
                root._volInitialized = true;
            } else if (pct !== root._lastVolume || muted !== root._lastMuted) {
                root._lastVolume = pct;
                root._lastMuted = muted;
                root.triggerOsd(root.volumeIconFor(pct, muted), pct, muted);
            }

            const micPct = Math.max(0, Math.min(100, micVolume));
            if (!root._micInitialized) {
                root._lastMicVolume = micPct;
                root._lastMicMuted = micMuted;
                root._micInitialized = true;
            } else if (micPct !== root._lastMicVolume || micMuted !== root._lastMicMuted) {
                root._lastMicVolume = micPct;
                root._lastMicMuted = micMuted;
                root.triggerOsd(root.micIconFor(micMuted), micPct, micMuted);
            }
        }
        function onBrightnessUpdated(percent) {
            const pct = Math.max(0, Math.min(100, percent));
            if (!root._blInitialized) {
                root._lastBrightness = pct;
                root._blInitialized = true;
                return;
            }
            if (pct !== root._lastBrightness) {
                root._lastBrightness = pct;
                root.triggerOsd(root.brightnessIconFor(pct), pct, false);
            }
        }
    }

    // --- Volume monitoring via wpctl + pactl subscribe ---
    Process {
        id: wpctlQuery
        command: ["wpctl", "get-volume", "@DEFAULT_AUDIO_SINK@"]
        running: !root.useDaemon
        stdout: StdioCollector {
            onStreamFinished: {
                const m = text.match(/Volume:\s*([0-9.]+)/);
                if (!m)
                    return;

                const pct = Math.max(0, Math.min(root.maxVolume,
                    Math.round(parseFloat(m[1]) * 100)));
                const muted = text.indexOf("[MUTED]") !== -1;

                if (!root._volInitialized) {
                    root._lastVolume = pct;
                    root._lastMuted = muted;
                    root._volInitialized = true;
                    return;
                }

                if (pct !== root._lastVolume || muted !== root._lastMuted) {
                    root._lastVolume = pct;
                    root._lastMuted = muted;
                    root.triggerOsd(root.volumeIconFor(pct, muted), pct, muted);
                }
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
                if (!m)
                    return;

                const pct = Math.max(0, Math.min(100, Math.round(parseFloat(m[1]) * 100)));
                const muted = text.indexOf("[MUTED]") !== -1;

                if (!root._micInitialized) {
                    root._lastMicVolume = pct;
                    root._lastMicMuted = muted;
                    root._micInitialized = true;
                    return;
                }

                if (pct !== root._lastMicVolume || muted !== root._lastMicMuted) {
                    root._lastMicVolume = pct;
                    root._lastMicMuted = muted;
                    root.triggerOsd(root.micIconFor(muted), pct, muted);
                }
            }
        }
    }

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
            if (root.useDaemon)
                return;
            wpctlQuery.running = true;
            micQuery.running = true;
            pactlStream.running = true;
        }
    }

    // --- Brightness monitoring via /sys/class/backlight/* + udevadm ---
    Process {
        id: detectBacklight
        command: ["sh", "-c", "ls /sys/class/backlight/ 2>/dev/null | head -n1 || true"]
        running: !root.useDaemon
        stdout: StdioCollector {
            onStreamFinished: {
                const name = text.trim();
                if (name.length > 0) {
                    root._backlightName = name;
                    root._backlightPresent = true;
                    blMaxFile.reload();
                    blCurFile.reload();
                } else {
                    root._backlightPresent = false;
                }
            }
        }
    }

    FileView {
        id: blMaxFile
        path: "/sys/class/backlight/" + root._backlightName + "/max_brightness"
        preload: true
        printErrors: false
        onLoaded: {
            const v = parseInt(text().trim(), 10);
            if (!isNaN(v) && v > 0) {
                root._backlightMax = v;
                root._evaluateBrightness();
            }
        }
    }

    FileView {
        id: blCurFile
        path: "/sys/class/backlight/" + root._backlightName + "/brightness"
        preload: true
        printErrors: false
        onLoaded: {
            const v = parseInt(text().trim(), 10);
            if (!isNaN(v)) {
                root._backlightCur = v;
                root._evaluateBrightness();
            }
        }
    }

    function _evaluateBrightness() {
        if (root._backlightMax <= 1)
            return;
        const pct = Math.max(0, Math.min(100, Math.round((root._backlightCur / root._backlightMax) * 100)));

        if (!root._blInitialized) {
            root._lastBrightness = pct;
            root._blInitialized = true;
            return;
        }

        if (pct !== root._lastBrightness) {
            root._lastBrightness = pct;
            root.triggerOsd(root.brightnessIconFor(pct), pct, false);
        }
    }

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
        onTriggered: {
            if (!root.useDaemon)
                blUdevStream.running = true;
        }
    }

    Timer {
        interval: 1500
        running: root._backlightPresent && !blUdevStream.running && !root.useDaemon
        repeat: true
        onTriggered: blCurFile.reload()
    }
}
