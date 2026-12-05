import QtQuick
import Quickshell
import Quickshell.Io

Item {
    id: root

    property bool active: false
    property string icon: ""
    property int value: 0
    property bool isMuted: false
    property bool enabled: true
    property int timeoutMs: 1500
    property int maxVolume: 150

    // Internal volume & brightness tracking
    property bool _volInitialized: false
    property int _lastVolume: -1
    property bool _lastMuted: false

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
        root.icon = osdIcon;
        root.value = osdValue;
        root.isMuted = muted;
        root.active = true;
        hideTimer.restart();
        root.osdTriggered(osdIcon, osdValue, muted);
    }

    Timer {
        id: hideTimer
        interval: Math.max(500, root.timeoutMs)
        repeat: false
        onTriggered: root.active = false
    }

    // --- Volume monitoring via wpctl + pactl subscribe ---
    Process {
        id: wpctlQuery
        command: ["wpctl", "get-volume", "@DEFAULT_AUDIO_SINK@"]
        running: true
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

    // --- Brightness monitoring via /sys/class/backlight/* + udevadm ---
    Process {
        id: detectBacklight
        command: ["sh", "-c", "ls /sys/class/backlight/ 2>/dev/null | head -n1 || true"]
        running: true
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

    Timer {
        interval: 1500
        running: root._backlightPresent
        repeat: true
        onTriggered: blCurFile.reload()
    }
}
