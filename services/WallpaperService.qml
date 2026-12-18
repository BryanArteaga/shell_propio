import QtQuick
import Quickshell
import Quickshell.Io

Item {
    id: root

    property string wallpaperDirectory: Quickshell.env("HOME") + "/Pictures/Wallpapers"
    property string fitMode: "fill"
    property string transitionEffect: "zoom"
    property int transitionDuration: 650
    property bool autoRotate: false
    property int autoRotateMinutes: 30
    readonly property string fallbackDirectory: Quickshell.env("HOME") + "/Wallpapers"
    property var paths: []
    property bool scanning: false
    property string errorMessage: ""
    property string pendingPath: ""
    property string currentPath: ""
    property string transitionFromPath: ""
    property string transitionToPath: ""
    property real transitionProgress: 0
    property bool transitionActive: false
    property string scanOutput: ""
    property bool scannedFallback: false
    property bool stoppingForReplacement: false

    onFitModeChanged: {
        if (root.currentPath.length > 0)
            root.startApply(root.currentPath);
    }

    onWallpaperDirectoryChanged: root.scan()

    function scanDirectory(path) {
        root.scanOutput = "";
        root.scanning = true;
        scanner.exec([
            "find", path, "-maxdepth", "1", "-type", "f",
            "(", "-iname", "*.jpg", "-o", "-iname", "*.jpeg", "-o",
            "-iname", "*.png", "-o", "-iname", "*.webp", ")",
            "-print"
        ]);
    }

    function scan() {
        root.errorMessage = "";
        root.scannedFallback = false;
        root.scanDirectory(root.wallpaperDirectory);
    }

    function handleScanFinished(code) {
        const results = root.scanOutput.split(/\r?\n/)
            .map(path => path.trim())
            .filter(path => path.length > 0)
            .sort((a, b) => a.localeCompare(b));

        if (results.length === 0 && !root.scannedFallback
                && root.fallbackDirectory !== root.wallpaperDirectory) {
            root.scannedFallback = true;
            root.scanDirectory(root.fallbackDirectory);
            return;
        }

        root.scanning = false;
        if (code !== 0 && results.length === 0) {
            root.errorMessage = "No se pudieron leer las carpetas de wallpapers.";
            console.warn("WallpaperService: wallpaper scan failed with exit code", code);
            return;
        }

        const changed = results.length !== root.paths.length
            || results.some((path, index) => path !== root.paths[index]);
        if (changed)
            root.paths = results;
    }

    function apply(path) {
        if (!root.paths.includes(path)) {
            console.warn("WallpaperService: refusing an unknown wallpaper path");
            return;
        }

        const fromPath = root.transitionActive
            ? root.transitionFromPath : root.currentPath;
        root.pendingPath = path;
        if (fromPath.length === 0 || fromPath === path
                || root.transitionEffect === "none" || root.transitionDuration <= 0) {
            transitionAnimation.stop();
            root.transitionActive = false;
            root.startApply(path);
            return;
        }

        root.transitionFromPath = fromPath;
        root.transitionToPath = path;
        root.transitionProgress = 0;
        root.transitionActive = true;
        transitionAnimation.restart();
    }

    function moveWallpaper(direction) {
        const count = root.paths.length;
        if (count === 0) {
            console.warn("WallpaperService: no wallpapers are available");
            return;
        }

        const selectedPath = root.transitionActive
            ? root.transitionToPath : root.currentPath;
        const currentIndex = root.paths.indexOf(selectedPath);
        const nextIndex = currentIndex < 0
            ? (direction > 0 ? 0 : count - 1)
            : (currentIndex + direction + count) % count;
        root.apply(root.paths[nextIndex]);
    }

    function next() {
        root.moveWallpaper(1);
    }

    function prev() {
        root.moveWallpaper(-1);
    }

    function startApply(path) {
        root.pendingPath = path;
        if (applyProcess.running) {
            root.stoppingForReplacement = true;
            applyProcess.running = false;
            restartApplyTimer.restart();
            return;
        }
        if (restartApplyTimer.running) {
            restartApplyTimer.restart();
            return;
        }
        root.startApplyNow();
    }

    function startApplyNow() {
        const path = root.pendingPath;
        if (path.length === 0)
            return;
        revealTimer.stop();
        applyProcess.exec([
            "sh", "-c",
            "save_path() { mkdir -p \"$HOME/.cache\" && printf '%s\\n' \"$1\" > \"$HOME/.cache/current_wallpaper\"; }; " +
            "if command -v swaybg >/dev/null 2>&1; then save_path \"$1\" && exec swaybg -i \"$1\" -m \"$2\" -c \"#000000\"; fi; " +
            "if command -v swww >/dev/null 2>&1; then " +
            "if [ \"$2\" != \"fill\" ]; then echo 'WallpaperService: swaybg is required for non-fill modes' >&2; exit 127; fi; " +
            "swww img --transition-type grow --transition-pos center --transition-duration 1.2 \"$1\" && { save_path \"$1\"; exit 0; }; " +
            "fi; " +
            "exit 127",
            "launcher", path, root.fitMode
        ]);
    }

    Component.onCompleted: root.scan()

    Timer {
        id: restartApplyTimer
        interval: 60
        repeat: false
        onTriggered: {
            if (applyProcess.running) {
                restartApplyTimer.restart();
                return;
            }
            root.startApplyNow();
        }
    }

    Timer {
        interval: Math.max(1, root.autoRotateMinutes) * 60000
        running: root.autoRotate
        repeat: true
        onTriggered: root.next()
    }

    NumberAnimation {
        id: transitionAnimation
        target: root
        property: "transitionProgress"
        from: 0
        to: 1
        duration: Math.max(200, Math.min(1000, root.transitionDuration))
        easing.type: Easing.InOutCubic
        onFinished: {
            root.transitionToPath = root.pendingPath;
            root.startApply(root.pendingPath);
        }
    }

    Timer {
        id: revealTimer
        interval: 1500
        repeat: false
        onTriggered: root.transitionActive = false
    }

    Process {
        command: ["sh", "-c", "if [ -r \"$HOME/.cache/current_wallpaper\" ]; then cat \"$HOME/.cache/current_wallpaper\"; fi"]
        running: true
        stdout: StdioCollector {
            onStreamFinished: {
                const path = text.trim();
                if (path.length > 0) {
                    root.currentPath = path;
                    root.startApply(path);
                }
            }
        }
    }

    FileView {
        path: Quickshell.env("HOME") + "/.cache/current_wallpaper"
        watchChanges: true
        preload: true
        printErrors: false
        onLoaded: root.currentPath = text().trim()
        onFileChanged: reload()
    }

    Process {
        id: scanner
        stdout: StdioCollector {
            onStreamFinished: root.scanOutput = text
        }
        stderr: StdioCollector {
            onStreamFinished: {
                if (text.trim().length > 0)
                    console.warn("WallpaperService:", text.trim());
            }
        }
        onExited: (code, status) => root.handleScanFinished(code)
    }

    Process {
        id: applyProcess
        stderr: StdioCollector {
            onStreamFinished: {
                if (text.trim().length > 0)
                    console.warn("WallpaperService:", text.trim());
            }
        }
        onStarted: {
            if (root.transitionActive && root.transitionProgress >= 1
                    && !root.stoppingForReplacement) {
                revealTimer.restart();
            }
        }
        onExited: (code, status) => {
            if (root.stoppingForReplacement) {
                root.stoppingForReplacement = false;
                return;
            }
            if (code === 0) {
                if (root.transitionActive && root.transitionProgress >= 1)
                    revealTimer.restart();
                return;
            }
            revealTimer.stop();
            root.transitionActive = false;
            console.warn("WallpaperService: swaybg/swww could not apply the selected wallpaper (exit code", code, ")");
        }
    }
}
