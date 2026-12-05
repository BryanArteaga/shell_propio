import QtQuick
import QtQuick.Effects
import QtQuick.Layouts
import Quickshell
import Quickshell.Io
import Quickshell.Wayland
import "../services" as Services

PanelWindow {
    id: root

    required property var wallpaperService
    property var shellConfig: null
    property bool active: false
    property int selectedIndex: 0

    readonly property string currentStyle: root.shellConfig
        ? root.shellConfig.wallpaperStyle : "hancore"
    readonly property string fitMode: root.shellConfig
        ? root.shellConfig.wallpaperFitMode : "fill"
    readonly property bool hancoreStyle: root.currentStyle === "hancore"
    readonly property bool fanStyle: root.currentStyle === "fan"
    readonly property var fitModes: ["fill", "fit", "stretch", "center", "tile"]

    readonly property string fitModeLabel: {
        const labels = {
            fill: "Rellenar",
            fit: "Contener",
            stretch: "Estirar",
            center: "Centrar",
            tile: "Mosaico"
        };
        return labels[root.fitMode] || "Rellenar";
    }

    signal closeRequested()
    signal toggleRequested()

    function wallpaperName(path) {
        return String(path || "").split("/").pop()
            .replace(/\.[^.]+$/, "")
            .replace(/[-_]+/g, " ");
    }

    function wallpaperUrl(path) {
        return "file://" + String(path || "").split("/")
            .map(segment => encodeURIComponent(segment))
            .join("/");
    }

    function stepSelection(direction) {
        const count = root.wallpaperService ? root.wallpaperService.paths.length : 0;
        if (count === 0)
            return;
        if (root.hancoreStyle)
            hancorePanel.stepSelection(direction);
        else if (root.fanStyle)
            fanPanel.stepSelection(direction);
        else
            carousel.currentIndex = (carousel.currentIndex + direction + count) % count;
    }

    function nextWallpaper() {
        root.stepSelection(1);
    }

    function prevWallpaper() {
        root.stepSelection(-1);
    }

    function cycleFitMode() {
        const index = root.fitModes.indexOf(root.fitMode);
        const nextMode = root.fitModes[(index + 1 + root.fitModes.length)
            % root.fitModes.length];
        if (root.shellConfig)
            root.shellConfig.setWallpaperFitMode(nextMode);
    }

    function applySelection() {
        const paths = root.wallpaperService ? root.wallpaperService.paths : [];
        const index = root.hancoreStyle ? hancorePanel.currentIndex
            : (root.fanStyle ? fanPanel.currentIndex : carousel.currentIndex);
        const path = paths[index];
        if (!path)
            return;
        root.wallpaperService.apply(path);
        root.closeRequested();
    }

    anchors {
        top: true
        left: true
        right: true
        bottom: true
    }
    margins.bottom: 0
    implicitHeight: root.hancoreStyle ? 400 : (root.fanStyle ? 440 : 270)
    color: "transparent"
    exclusionMode: ExclusionMode.Ignore
    visible: root.active || backdrop.opacity > 0.01

    WlrLayershell.namespace: "shell-propio-wallpaper"
    WlrLayershell.layer: WlrLayer.Overlay
    WlrLayershell.keyboardFocus: root.active
        ? WlrKeyboardFocus.Exclusive : WlrKeyboardFocus.None

    IpcHandler {
        target: "wallpaper"
        function toggle(): void {
            root.toggleRequested();
        }
        function setStyle(style: string): void {
            if (root.shellConfig)
                root.shellConfig.setWallpaperStyle(style);
            else
                console.warn("WallpaperSwitcher: ShellConfig is unavailable");
        }
        function next(): void {
            if (root.wallpaperService)
                root.wallpaperService.next();
        }
        function prev(): void {
            if (root.wallpaperService)
                root.wallpaperService.prev();
        }
        function setFitMode(mode: string): void {
            if (root.shellConfig)
                root.shellConfig.setWallpaperFitMode(mode);
            else
                console.warn("WallpaperSwitcher: ShellConfig is unavailable");
        }
    }

    Rectangle {
        id: fitModeButton
        z: 3
        visible: root.active
        width: 146
        height: 36
        radius: 18
        color: Services.ShellConfig.bgPrimary
        border.width: 1
        border.color: Services.ShellConfig.borderSubtle
        anchors {
            top: parent.top
            right: parent.right
            topMargin: 28
            rightMargin: 32
        }

        Row {
            anchors.centerIn: parent
            spacing: 8
            Text {
                text: "Ajuste"
                color: Services.ShellConfig.textSecondary
                font.family: "Red Hat Text"
                font.pixelSize: 10
            }
            Text {
                text: root.fitModeLabel + "  ↻"
                color: Services.ShellConfig.accentColor
                font.family: "Red Hat Text"
                font.pixelSize: 10
                font.weight: Font.DemiBold
            }
        }

        MouseArea {
            anchors.fill: parent
            cursorShape: Qt.PointingHandCursor
            onClicked: root.cycleFitMode()
        }
    }

    Rectangle {
        id: backdrop
        anchors.fill: parent
        color: Qt.rgba(0, 0, 0,
            Number(Services.ShellConfig.getSetting("modalBackdropOpacity")))
        opacity: root.active ? 1 : 0
        Behavior on opacity {
            NumberAnimation { duration: 180 }
        }

        MouseArea {
            anchors.fill: parent
            enabled: root.active
            acceptedButtons: Qt.LeftButton
            onClicked: root.closeRequested()
        }
    }

    WheelHandler {
        enabled: root.active
        onWheel: event => {
            const delta = event.angleDelta.y;
            if (delta === 0)
                return;
            event.accepted = true;
            if (wheelDebounce.running)
                return;
            if (delta > 0)
                root.prevWallpaper();
            else
                root.nextWallpaper();
            wheelDebounce.start();
        }
    }

    Timer {
        id: wheelDebounce
        interval: 80
        repeat: false
    }

    onActiveChanged: {
        if (root.active && root.wallpaperService) {
            root.selectedIndex = 0;
            hancorePanel.currentIndex = 0;
            fanPanel.currentIndex = 0;
            if (!root.wallpaperService.scanning)
                root.wallpaperService.scan();
            Qt.callLater(() => {
                if (root.hancoreStyle)
                    hancorePanel.forceActiveFocus();
                else if (root.fanStyle)
                    fanPanel.forceActiveFocus();
                else
                    content.forceActiveFocus();
            });
        }
    }

    onCurrentStyleChanged: {
        if (root.active) {
            Qt.callLater(() => {
                if (root.hancoreStyle)
                    hancorePanel.forceActiveFocus();
                else if (root.fanStyle)
                    fanPanel.forceActiveFocus();
                else
                    content.forceActiveFocus();
            });
        }
    }

    Connections {
        target: root.wallpaperService
        function onPathsChanged() {
            root.selectedIndex = 0;
            carousel.currentIndex = 0;
            hancorePanel.currentIndex = 0;
            fanPanel.currentIndex = 0;
        }
    }

    mask: Region {
        Region {
            item: backdrop
        }
    }

    Rectangle {
        id: panel
        z: 1
        visible: root.active && root.currentStyle === "carousel"
        width: Math.min(1180, parent.width - 32)
        height: 270
        radius: 24
        color: Services.ShellConfig.bgPrimary
        border.width: 1
        border.color: Services.ShellConfig.borderSubtle
        anchors {
            horizontalCenter: parent.horizontalCenter
            bottom: parent.bottom
            bottomMargin: 32
        }
        layer.enabled: true
        layer.smooth: true
        opacity: root.active ? 1 : 0
        scale: root.active ? 1 : 0.97
        Behavior on opacity { NumberAnimation { duration: 170; easing.type: Easing.OutCubic } }
        Behavior on scale { NumberAnimation { duration: 170; easing.type: Easing.OutCubic } }

        Rectangle {
            id: shadowSource
            anchors.fill: parent
            radius: parent.radius
            color: Services.ShellConfig.bgPrimary
            visible: false
            layer.enabled: true
        }

        MultiEffect {
            anchors.fill: shadowSource
            source: shadowSource
            autoPaddingEnabled: true
            shadowEnabled: true
            shadowColor: "#cc000000"
            shadowBlur: 0.8
            shadowVerticalOffset: 8
            shadowHorizontalOffset: 0
        }

        MouseArea {
            anchors.fill: parent
            acceptedButtons: Qt.AllButtons
            onClicked: root.closeRequested()
        }

        Item {
            id: content
            anchors.fill: parent
            anchors.margins: 14
            focus: root.active
            Keys.priority: Keys.BeforeItem

            Keys.onPressed: event => {
                if (event.key === Qt.Key_Escape) {
                    root.closeRequested();
                    event.accepted = true;
                } else if (event.key === Qt.Key_Left) {
                    root.stepSelection(-1);
                    event.accepted = true;
                } else if (event.key === Qt.Key_Right) {
                    root.stepSelection(1);
                    event.accepted = true;
                } else if (event.key === Qt.Key_Return || event.key === Qt.Key_Enter) {
                    root.applySelection();
                    event.accepted = true;
                }
            }

            ColumnLayout {
                anchors.fill: parent
                spacing: 8

                PathView {
                    id: carousel
                    Layout.fillWidth: true
                    Layout.fillHeight: true
                    clip: true
                    model: root.wallpaperService ? root.wallpaperService.paths : []
                    pathItemCount: 5
                    interactive: false
                    preferredHighlightBegin: 0.5
                    preferredHighlightEnd: 0.5
                    highlightRangeMode: PathView.StrictlyEnforceRange
                    highlightMoveDuration: 170
                    snapMode: PathView.SnapToItem
                    onCurrentIndexChanged: root.selectedIndex = currentIndex

                    path: Path {
                        startX: carousel.width * 0.02
                        startY: carousel.height / 2
                        PathLine { x: carousel.width * 0.25; y: carousel.height / 2 }
                        PathLine { x: carousel.width * 0.50; y: carousel.height / 2 }
                        PathLine { x: carousel.width * 0.75; y: carousel.height / 2 }
                        PathLine { x: carousel.width * 0.98; y: carousel.height / 2 }
                    }

                    delegate: Item {
                        id: wallpaperCard
                        required property string modelData
                        required property int index
                        readonly property int itemDistance: {
                            const count = root.wallpaperService
                                ? root.wallpaperService.paths.length : 0;
                            if (count < 2)
                                return 0;
                            let distance = index - carousel.currentIndex;
                            if (distance > count / 2)
                                distance -= count;
                            else if (distance < -count / 2)
                                distance += count;
                            return distance;
                        }
                        readonly property int absoluteDistance: Math.abs(itemDistance)
                        readonly property bool selected: absoluteDistance === 0
                        width: 340
                        height: 192
                        scale: selected ? 1 : (absoluteDistance === 1 ? 0.82 : 0.68)
                        opacity: selected ? 1 : (absoluteDistance === 1 ? 0.55 : 0.3)
                        z: 5 - absoluteDistance

                        Behavior on scale {
                            NumberAnimation { duration: 170; easing.type: Easing.OutCubic }
                        }
                        Behavior on opacity {
                            NumberAnimation { duration: 170; easing.type: Easing.OutCubic }
                        }

                        Rectangle {
                            id: cardShadowSource
                            anchors.fill: wallpaperPreview
                            radius: wallpaperPreview.radius
                            color: Services.ShellConfig.bgCard
                            visible: false
                            layer.enabled: true
                        }

                        MultiEffect {
                            anchors.fill: cardShadowSource
                            source: cardShadowSource
                            autoPaddingEnabled: true
                            shadowEnabled: true
                            shadowColor: "#dd000000"
                            shadowBlur: 0.7
                            shadowVerticalOffset: 7
                            shadowHorizontalOffset: 0
                            visible: wallpaperCard.selected
                        }

                        Rectangle {
                            id: wallpaperPreview
                            width: 340
                            height: 192
                            radius: 16
                            color: Services.ShellConfig.bgCard
                            border.width: wallpaperCard.selected ? 2 : 1
                            border.color: wallpaperCard.selected ? Services.ShellConfig.accentColor : Services.ShellConfig.borderSubtle
                            clip: true

                            Image {
                                anchors.fill: parent
                                source: root.wallpaperUrl(wallpaperCard.modelData)
                                sourceSize: Qt.size(400, 225)
                                fillMode: Image.PreserveAspectCrop
                                asynchronous: true
                                cache: true
                            }

                            MouseArea {
                                anchors.fill: parent
                                cursorShape: Qt.PointingHandCursor
                                onClicked: {
                                    if (carousel.currentIndex === wallpaperCard.index)
                                        root.applySelection();
                                    else
                                        carousel.currentIndex = wallpaperCard.index;
                                }
                            }

                        }
                    }

                }

                RowLayout {
                    Layout.fillWidth: true
                    Layout.preferredHeight: 28
                    spacing: 8

                    Text {
                        Layout.fillWidth: true
                        text: {
                            const paths = root.wallpaperService ? root.wallpaperService.paths : [];
                            return paths.length > 0
                                ? root.wallpaperName(paths[carousel.currentIndex]) : "";
                        }
                        color: Services.ShellConfig.textPrimary
                        font.family: "Red Hat Text"
                        font.pixelSize: 11
                        font.weight: Font.DemiBold
                        elide: Text.ElideRight
                    }

                    Text {
                        Layout.preferredWidth: 80
                        horizontalAlignment: Text.AlignHCenter
                        text: {
                            const count = root.wallpaperService ? root.wallpaperService.paths.length : 0;
                            return count > 0 ? (carousel.currentIndex + 1) + " / " + count : "0 / 0";
                        }
                        color: Services.ShellConfig.textSecondary
                        font.family: "Red Hat Text"
                        font.pixelSize: 10
                    }

                    Text {
                        Layout.fillWidth: true
                        horizontalAlignment: Text.AlignRight
                        text: root.wallpaperService && root.wallpaperService.scanning
                            ? "Buscando…"
                            : (root.wallpaperService && root.wallpaperService.errorMessage
                                ? root.wallpaperService.errorMessage
                                : "← / → · rueda · Enter aplicar · Esc cerrar")
                        color: Services.ShellConfig.textSecondary
                        font.family: "Red Hat Text"
                        font.pixelSize: 9
                        elide: Text.ElideRight
                    }
                }
            }

        }
    }

    HancoreWallpaperView {
        id: hancorePanel
        z: 1
        width: 1340
        height: 460
        anchors.centerIn: parent
        visible: root.active && root.hancoreStyle
        focus: root.active && root.hancoreStyle
        wallpaperService: root.wallpaperService
        onNavigationRequested: direction => root.stepSelection(direction)
        onCloseRequested: root.closeRequested()
    }

    FanWallpaperView {
        id: fanPanel
        z: 1
        width: 1320
        height: 440
        anchors.centerIn: parent
        visible: root.active && root.fanStyle
        focus: root.active && root.fanStyle
        wallpaperService: root.wallpaperService
        onNavigationRequested: direction => root.stepSelection(direction)
        onCloseRequested: root.closeRequested()
    }
}
