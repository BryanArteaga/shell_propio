import QtQuick
import Quickshell
import Quickshell.Io

Item {
    id: root

    readonly property string homeDirectory: Quickshell.env("HOME")
    readonly property string wallpaperStateFile: root.homeDirectory
        + "/.cache/current_wallpaper"
    readonly property string maskCacheDirectory: root.homeDirectory
        + "/.cache/wallpaper_masks"
    property string wallpaperPath: ""
    property string maskPath: ""
    property string generatingFor: ""
    property string runningFor: ""
    property bool generating: false
    property bool enabled: false

    function setWallpaperPath(path) {
        const normalized = String(path || "").trim();
        if (normalized === root.wallpaperPath)
            return;

        root.wallpaperPath = normalized;
        root.maskPath = "";
        root.generatingFor = normalized;
        if (root.enabled && normalized.length > 0)
            generationTimer.restart();
    }

    function clearCache() {
        root.maskPath = "";
        cacheCleaner.exec([
            "sh", "-c",
            "if [ -d \"$1\" ]; then find \"$1\" -maxdepth 1 -type f -name '*.png' -delete; fi",
            "depth-cache",
            root.maskCacheDirectory
        ]);
    }

    function generateMask() {
        if (!root.enabled || root.generating || root.generatingFor.length === 0)
            return;
        root.generating = true;
        root.runningFor = root.generatingFor;
        maskGenerator.exec([
            "python3",
            "-c",
            [
                "import hashlib, os, sys",
                "source, cache = sys.argv[1:3]",
                "try:",
                "    stat = os.stat(source)",
                "except OSError as error:",
                "    print('DepthService: cannot read wallpaper: ' + str(error), file=sys.stderr)",
                "    sys.exit(2)",
                "key = (os.path.realpath(source) + ':' + str(stat.st_size) + ':' + str(stat.st_mtime_ns)).encode()",
                "digest = hashlib.md5(key).hexdigest()",
                "os.makedirs(cache, exist_ok=True)",
                "target = os.path.join(cache, digest + '.png')",
                "if os.path.isfile(target):",
                "    print(target)",
                "    sys.exit(0)",
                "try:",
                "    from PIL import Image",
                "    from rembg import remove",
                "except ImportError as error:",
                "    print('DepthService: rembg/Pillow unavailable; using wallpaper without depth mask (' + str(error) + ')', file=sys.stderr)",
                "    sys.exit(3)",
                "temporary = target + '.' + str(os.getpid()) + '.tmp.png'",
                "try:",
                "    with Image.open(source) as image:",
                "        result = remove(image)",
                "        result.save(temporary, format='PNG')",
                "    os.replace(temporary, target)",
                "    print(target)",
                "except Exception as error:",
                "    try:",
                "        os.unlink(temporary)",
                "    except OSError:",
                "        pass",
                "    print('DepthService: failed to generate subject mask: ' + str(error), file=sys.stderr)",
                "    sys.exit(4)"
            ].join("\n"),
            root.runningFor,
            root.maskCacheDirectory
        ]);
    }

    FileView {
        id: wallpaperState
        path: root.wallpaperStateFile
        watchChanges: true
        preload: true
        printErrors: false
        onLoaded: root.setWallpaperPath(text().trim())
        onFileChanged: reload()
    }

    onEnabledChanged: {
        if (root.enabled && root.wallpaperPath.length > 0 && root.maskPath.length === 0) {
            root.generatingFor = root.wallpaperPath;
            generationTimer.restart();
        }
    }

    Timer {
        id: generationTimer
        interval: 80
        repeat: false
        onTriggered: root.generateMask()
    }

    Process {
        id: maskGenerator
        stdout: StdioCollector {
            onStreamFinished: {
                if (root.runningFor === root.wallpaperPath)
                    root.maskPath = text.trim();
            }
        }
        stderr: StdioCollector {
            onStreamFinished: {
                if (text.trim().length > 0)
                    console.warn(text.trim());
            }
        }
        onExited: (code, status) => {
            root.generating = false;
            if (code !== 0 && code !== 3)
                console.warn("DepthService: mask generator exited with code", code);
            if (root.runningFor !== root.wallpaperPath) {
                root.generatingFor = root.wallpaperPath;
                if (root.enabled && root.generatingFor.length > 0)
                    generationTimer.restart();
            }
        }

    }

    Process {
        id: cacheCleaner
        stderr: StdioCollector {
            onStreamFinished: {
                if (text.trim().length > 0)
                    console.warn("DepthService: could not clear mask cache:", text.trim());
            }
        }
        onExited: (code, status) => {
            if (code !== 0) {
                console.warn("DepthService: cache cleanup failed with exit code", code);
                return;
            }
            if (root.enabled && root.wallpaperPath.length > 0) {
                root.generatingFor = root.wallpaperPath;
                generationTimer.restart();
            }
        }
    }
}
