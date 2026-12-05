pragma Singleton

import QtQuick
import Quickshell.Io

Item {
    id: root

    width: 0
    height: 0
    visible: false

    property string wallpaperStyle: "hancore"
    property bool userChangedStyle: false
    property bool loaded: false
    property string pendingStyle: ""
    property var settings: ({})

    function setWallpaperStyle(style) {
        if (style !== "hancore" && style !== "carousel" && style !== "fan") {
            console.warn("ShellConfig: unsupported wallpaper style:", style);
            return;
        }

        root.userChangedStyle = true;
        root.wallpaperStyle = style;
        if (!root.loaded) {
            root.pendingStyle = style;
            return;
        }
        root.persistStyle(style);
    }

    function persistStyle(style) {
        root.settings = Object.assign({}, root.settings, { wallpaperStyle: style });
        configWriter.exec([
            "sh", "-c",
            "mkdir -p \"$HOME/.config/quickshell\" && printf '%s\\n' \"$1\" > \"$HOME/.config/quickshell/shell_config.json\"",
            "shell-config",
            JSON.stringify(root.settings, null, 2)
        ]);
    }

    function loadSettings(data) {
        if (data.trim()) {
            try {
                const loadedSettings = JSON.parse(data);
                if (loadedSettings && typeof loadedSettings === "object"
                        && !Array.isArray(loadedSettings)) {
                    root.settings = loadedSettings;
                    if (!root.userChangedStyle
                            && (loadedSettings.wallpaperStyle === "hancore"
                                || loadedSettings.wallpaperStyle === "carousel"
                                || loadedSettings.wallpaperStyle === "fan")) {
                        root.wallpaperStyle = loadedSettings.wallpaperStyle;
                    } else if (loadedSettings.wallpaperStyle !== undefined
                            && loadedSettings.wallpaperStyle !== "hancore"
                            && loadedSettings.wallpaperStyle !== "carousel"
                            && loadedSettings.wallpaperStyle !== "fan") {
                        console.warn("ShellConfig: invalid wallpaperStyle in shell_config.json");
                    }
                } else {
                    console.warn("ShellConfig: shell_config.json must contain a JSON object");
                }
            } catch (error) {
                console.warn("ShellConfig: could not parse shell_config.json:", error);
            }
        }

        root.loaded = true;
        if (root.pendingStyle.length > 0) {
            const style = root.pendingStyle;
            root.pendingStyle = "";
            root.persistStyle(style);
        }
    }

    Process {
        id: configReader
        command: [
            "sh", "-c",
            "if [ -r \"$HOME/.config/quickshell/shell_config.json\" ]; then cat \"$HOME/.config/quickshell/shell_config.json\"; fi"
        ]
        running: true

        stdout: StdioCollector {
            onStreamFinished: root.loadSettings(text)
        }
        stderr: StdioCollector {
            onStreamFinished: {
                if (text.trim())
                    console.warn("ShellConfig: config read failed:", text.trim());
            }
        }

        onExited: (exitCode, exitStatus) => {
            if (exitCode !== 0) {
                console.warn("ShellConfig: config read failed with exit code", exitCode);
                root.loadSettings("");
            }
        }
    }

    Process {
        id: configWriter

        stderr: StdioCollector {
            onStreamFinished: {
                if (text.trim())
                    console.warn("ShellConfig: config write failed:", text.trim());
            }
        }

        onExited: (exitCode, exitStatus) => {
            if (exitCode !== 0)
                console.warn("ShellConfig: could not persist wallpaper style (exit", exitCode, ")");
        }
    }
}
