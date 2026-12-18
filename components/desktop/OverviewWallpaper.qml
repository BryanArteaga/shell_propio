import QtQuick
import QtQuick.Effects
import Quickshell
import Quickshell.Io
import Quickshell.Wayland

import "../../services" as Services

PanelWindow {
    id: root

    property string wallpaperPath: ""

    readonly property int wallpaperFillMode: {
        switch (Services.ShellConfig.wallpaperFitMode) {
        case "fit": return Image.PreserveAspectFit;
        case "stretch": return Image.Stretch;
        case "center": return Image.Pad;
        case "tile": return Image.Tile;
        default: return Image.PreserveAspectCrop;
        }
    }

    function wallpaperUrl(path) {
        if (!path)
            return "";
        return "file://" + String(path).split("/")
            .map(segment => encodeURIComponent(segment))
            .join("/");
    }

    anchors {
        top: true
        bottom: true
        left: true
        right: true
    }
    color: "transparent"
    exclusionMode: ExclusionMode.Ignore

    WlrLayershell.namespace: "shell-propio-overview-wallpaper"
    WlrLayershell.layer: WlrLayer.Background
    WlrLayershell.keyboardFocus: WlrKeyboardFocus.None

    mask: Region {}

    FileView {
        path: Quickshell.env("HOME") + "/.cache/current_wallpaper"
        watchChanges: true
        preload: true
        printErrors: false
        onLoaded: root.wallpaperPath = text().trim()
        onFileChanged: reload()
    }

    Image {
        id: wallpaperImage
        anchors.fill: parent
        source: root.wallpaperUrl(root.wallpaperPath)
        sourceSize: Qt.size(
            Math.max(1, Math.ceil(width * Screen.devicePixelRatio)),
            Math.max(1, Math.ceil(height * Screen.devicePixelRatio)))
        fillMode: root.wallpaperFillMode
        asynchronous: true
        cache: true
        smooth: true
        mipmap: true
        visible: false
    }

    MultiEffect {
        anchors.fill: parent
        source: wallpaperImage
        blurEnabled: true
        blur: 0.7
        blurMax: 48
        autoPaddingEnabled: false
    }
}
