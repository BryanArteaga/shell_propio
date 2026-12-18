import QtQuick
import QtQuick.Effects
import QtQuick.Layouts
import Quickshell
import Quickshell.Services.Mpris
import Quickshell.Wayland
import ".." as Components
import "../../services" as Services

PanelWindow {
    id: root

    required property var shellConfig
    required property var depthService
    required property var mediaService
    required property var systemMetrics
    required property var wallpaperService
    property var weatherService: null
    property bool editMode: false
    property var editingWidgets: []
    property bool editSessionActive: false
    signal editFinished()

    readonly property string style: root.shellConfig
        ? root.shellConfig.widgetsStyle : "off"
    readonly property var desktopWidgetList: {
        const stored = root.editMode
            ? root.editingWidgets
            : (root.shellConfig ? root.shellConfig.getSetting("desktopWidgets") : []);
        return Array.isArray(stored) ? stored : [];
    }
    readonly property var player: root.mediaService ? root.mediaService.activePlayer : null
    readonly property bool playerPlaying: root.player !== null
        && root.player.playbackState === MprisPlaybackState.Playing
    readonly property string artworkUrl: root.player && root.mediaService
        ? root.mediaService.artworkUrl(root.player) : ""
    readonly property real trackProgress: root.player && root.player.length > 0
        ? Math.max(0, Math.min(1, root.player.position / root.player.length)) : 0
    readonly property int wallpaperFillMode: {
        if (!root.shellConfig)
            return Image.PreserveAspectCrop;
        switch (root.shellConfig.wallpaperFitMode) {
        case "fit": return Image.PreserveAspectFit;
        case "stretch": return Image.Stretch;
        case "center": return Image.Pad;
        case "tile": return Image.Tile;
        default: return Image.PreserveAspectCrop;
        }
    }

    function requestArtwork() {
        if (root.style === "nothing" && root.mediaService)
            root.mediaService.requestArtwork(root.player);
    }

    function loadEditingWidgets() {
        const stored = root.shellConfig.getSetting("desktopWidgets");
        let widgets = Array.isArray(stored)
            ? stored.map(widget => Object.assign({}, widget)) : [];
        if (widgets.length === 0
                && !Boolean(root.shellConfig.getSetting("desktopWidgetsManaged"))) {
            const margin = Number(root.shellConfig.getSetting("widgetMargin"));
            if (root.style === "depth") {
                widgets = [{
                    id: "desktop-widget-depth-clock",
                    type: "depth-clock",
                    x: (root.width - 460) / 2,
                    y: root.height * Number(root.shellConfig.getSetting("depthClockY")) / 100,
                    width: 460,
                    height: 180,
                    backgroundOpacity: 0.35,
                    visible: true,
                    z: 1
                }];
            } else if (root.style === "nothing") {
                const seed = [];
                if (root.shellConfig.getSetting("nothingClockEnabled")) {
                    seed.push({
                        id: "desktop-widget-dot-clock",
                        type: "dot-clock",
                        x: margin,
                        y: root.height * 0.2,
                        width: 460,
                        height: 300,
                        backgroundOpacity: 0,
                        visible: true,
                        z: 1
                    });
                }
                if (root.shellConfig.getSetting("nothingMetricsEnabled")) {
                    seed.push({
                        id: "desktop-widget-system",
                        type: "system",
                        x: root.width - margin - 330,
                        y: root.height - margin - 220,
                        width: 330,
                        height: 220,
                        backgroundOpacity: 0.92,
                        visible: true,
                        z: 2
                    });
                }
                if (root.shellConfig.getSetting("nothingMediaEnabled")) {
                    seed.push({
                        id: "desktop-widget-media",
                        type: "media",
                        x: root.width - margin - 360,
                        y: root.height - margin - 220 - 142 - 24,
                        width: 360,
                        height: 142,
                        backgroundOpacity: 0.92,
                        visible: true,
                        z: 3
                    });
                }
                widgets = seed;
            }
        }
        root.editingWidgets = widgets;
        root.editSessionActive = true;
    }

    function persistEditingWidgets() {
        if (!root.editSessionActive)
            return;
        root.editSessionActive = false;
        root.shellConfig.setSetting("desktopWidgets", root.editingWidgets);
        root.editingWidgets = [];
    }

    onStyleChanged: root.requestArtwork()
    onPlayerChanged: root.requestArtwork()
    onEditModeChanged: {
        if (root.editMode)
            root.loadEditingWidgets();
        else
            root.persistEditingWidgets();
    }

    Component.onCompleted: {
        root.requestArtwork();
        if (root.editMode)
            root.loadEditingWidgets();
    }

    Connections {
        target: root.player
        function onTrackArtUrlChanged() {
            root.requestArtwork();
        }
    }

    function wallpaperUrl(path) {
        if (!path)
            return "";
        return "file://" + String(path).split("/")
            .map(segment => encodeURIComponent(segment))
            .join("/");
    }

    function spanishDate(date) {
        const weekdays = [
            "domingo", "lunes", "martes", "miércoles",
            "jueves", "viernes", "sábado"
        ];
        const months = [
            "enero", "febrero", "marzo", "abril", "mayo", "junio",
            "julio", "agosto", "septiembre", "octubre", "noviembre", "diciembre"
        ];
        return weekdays[date.getDay()] + ", " + date.getDate()
            + " de " + months[date.getMonth()];
    }

    function spanishDateLine(date) {
        const weekdays = [
            "domingo", "lunes", "martes", "miércoles",
            "jueves", "viernes", "sábado"
        ];
        const months = [
            "enero", "febrero", "marzo", "abril", "mayo", "junio",
            "julio", "agosto", "septiembre", "octubre", "noviembre", "diciembre"
        ];
        const thursday = new Date(Date.UTC(date.getFullYear(), date.getMonth(),
            date.getDate()));
        thursday.setUTCDate(thursday.getUTCDate()
            + 3 - ((thursday.getUTCDay() + 6) % 7));
        const yearStart = new Date(Date.UTC(thursday.getUTCFullYear(), 0, 1));
        const week = Math.ceil(((thursday - yearStart) / 86400000 + 1) / 7);
        return weekdays[date.getDay()].toUpperCase() + " · " + date.getDate()
            + " " + months[date.getMonth()].toUpperCase()
            + " · SEMANA " + week;
    }

    anchors {
        top: true
        bottom: true
        left: true
        right: true
    }
    color: "transparent"
    exclusionMode: ExclusionMode.Ignore
    visible: root.style !== "off" || root.desktopWidgetList.length > 0
        || root.editMode
        || (root.wallpaperService && root.wallpaperService.transitionActive)

    WlrLayershell.namespace: "shell-propio-desktop-widgets"
    WlrLayershell.layer: root.editMode ? WlrLayer.Overlay : WlrLayer.Bottom
    WlrLayershell.keyboardFocus: root.editMode
        ? WlrKeyboardFocus.Exclusive : WlrKeyboardFocus.None

    mask: root.editMode ? editorInputRegion : clickThroughRegion

    Region {
        id: clickThroughRegion
        Region {
            item: mediaHitbox.visible ? mediaHitbox : null
        }
        Region {
            item: widgetEditor.mediaFrame
        }
        Region {
            item: widgetEditor.calendarFrame
        }
    }

    Region {
        id: editorInputRegion
        x: 0
        y: 0
        width: root.width
        height: root.height
    }

    Image {
        id: wallpaperLayer
        anchors.fill: parent
        z: -2
        source: root.style === "depth"
            ? root.wallpaperUrl(root.depthService ? root.depthService.wallpaperPath : "") : ""
        sourceSize: Qt.size(
            Math.max(1, Math.ceil(width * Screen.devicePixelRatio)),
            Math.max(1, Math.ceil(height * Screen.devicePixelRatio)))
        fillMode: root.wallpaperFillMode
        asynchronous: true
        cache: true
        smooth: true
        mipmap: true
        visible: root.style === "depth"
    }

    Item {
        id: wallpaperTransition
        anchors.fill: parent
        z: -1
        visible: root.wallpaperService
            && root.wallpaperService.transitionActive
        clip: true

        Image {
            anchors.fill: parent
            source: root.wallpaperService
                && root.wallpaperService.transitionActive
                ? root.wallpaperUrl(root.wallpaperService.transitionFromPath) : ""
            sourceSize: Qt.size(
                Math.max(1, Math.ceil(width * Screen.devicePixelRatio)),
                Math.max(1, Math.ceil(height * Screen.devicePixelRatio)))
            fillMode: root.wallpaperFillMode
            asynchronous: true
            cache: true
            smooth: true
            mipmap: true
        }

        Image {
            anchors.fill: parent
            source: root.wallpaperService
                && root.wallpaperService.transitionActive
                ? root.wallpaperUrl(root.wallpaperService.transitionToPath) : ""
            sourceSize: Qt.size(
                Math.max(1, Math.ceil(width * Screen.devicePixelRatio)),
                Math.max(1, Math.ceil(height * Screen.devicePixelRatio)))
            fillMode: root.wallpaperFillMode
            asynchronous: true
            cache: true
            smooth: true
            mipmap: true
            opacity: root.wallpaperService
                ? root.wallpaperService.transitionProgress : 0
            scale: root.shellConfig.getSetting("transitionEffect") === "zoom"
                ? 1.04 - (root.wallpaperService
                    ? root.wallpaperService.transitionProgress * 0.04 : 0) : 1
            transformOrigin: Item.Center
        }
    }

    Item {
        id: depthClock
        visible: root.style === "depth"
            && !Boolean(root.shellConfig.getSetting("desktopWidgetsManaged"))
            && root.desktopWidgetList.length === 0
        anchors.horizontalCenter: parent.horizontalCenter
        y: parent.height
            * Number(root.shellConfig.getSetting("depthClockY")) / 100
        width: 680
        height: 205

        Column {
            anchors.centerIn: parent
            width: parent.width
            spacing: -8

            Text {
                id: depthDate
                width: parent.width
                text: root.spanishDate(depthClockSource.date)
                color: Services.ShellConfig.textPrimary
                font.family: "Red Hat Text"
                font.pixelSize: 18
                font.weight: Font.Medium
                horizontalAlignment: Text.AlignHCenter
            }

            Text {
                id: depthTime
                width: parent.width
                text: Qt.formatDateTime(depthClockSource.date,
                    root.shellConfig.getSetting("depthShowSeconds")
                        ? (root.shellConfig.getSetting("depthClock24h")
                            ? "HH:mm:ss" : "h:mm:ss AP")
                        : (root.shellConfig.getSetting("depthClock24h")
                            ? "HH:mm" : "h:mm AP"))
                color: Services.ShellConfig.textPrimary
                font.family: "Red Hat Text"
                font.pixelSize: Number(root.shellConfig.getSetting("depthClockFontSize"))
                font.weight: Font.ExtraBold
                horizontalAlignment: Text.AlignHCenter
                style: Text.Outline
                styleColor: "#66000000"
            }
        }
    }

    SystemClock {
        id: depthClockSource
        precision: root.shellConfig.getSetting("depthShowSeconds")
            ? SystemClock.Seconds : SystemClock.Minutes
    }

    Image {
        id: depthSubject
        anchors.fill: parent
        z: 2
        source: root.style === "depth"
            ? root.wallpaperUrl(root.depthService ? root.depthService.maskPath : "") : ""
        sourceSize: Qt.size(
            Math.max(1, Math.ceil(width * Screen.devicePixelRatio)),
            Math.max(1, Math.ceil(height * Screen.devicePixelRatio)))
        fillMode: root.wallpaperFillMode
        asynchronous: true
        cache: true
        smooth: true
        mipmap: true
        visible: root.style === "depth" && root.depthService
            && root.depthService.maskPath.length > 0
    }

    Item {
        id: nothingWidgets
        anchors.fill: parent
        visible: root.style === "nothing"
            && !Boolean(root.shellConfig.getSetting("desktopWidgetsManaged"))
            && root.desktopWidgetList.length === 0

        Canvas {
            anchors.fill: parent
            renderTarget: Canvas.FramebufferObject
            onPaint: {
                const context = getContext("2d");
                context.clearRect(0, 0, width, height);
                context.fillStyle = String(Services.ShellConfig.bgHover);
                for (let x = 24; x < width; x += 38) {
                    for (let y = 24; y < height; y += 38) {
                        context.beginPath();
                        context.arc(x, y, 1.15, 0, Math.PI * 2);
                        context.fill();
                    }
                }

            }
        }

        Item {
            id: clockCard
            x: Number(root.shellConfig.getSetting("widgetMargin"))
            y: parent.height * 0.2
            width: parent.width * 0.48
            height: parent.height * 0.48
            visible: Boolean(root.shellConfig.getSetting("nothingClockEnabled"))

            Rectangle {
                anchors.fill: parent
                radius: 16
                color: Services.ShellConfig.bgCard
                visible: Boolean(root.shellConfig.getSetting("nothingClockShowBackground"))
            }

            ColumnLayout {
                anchors.centerIn: parent
                width: Math.min(clockCard.width - 32,
                    25 * Math.min(20, clockCard.height / 10))
                spacing: 12

                Components.DotMatrixText {
                    Layout.fillWidth: true
                    Layout.preferredHeight: Math.min(clockCard.height * 0.66,
                        width * 7 / 25)
                    text: Qt.formatDateTime(nothingClock.date, "HH:mm")
                    maxDotSize: 20
                }

                Text {
                    Layout.fillWidth: true
                    text: root.spanishDateLine(nothingClock.date)
                    color: Services.ShellConfig.textSecondary
                    font.family: "Red Hat Mono"
                    font.pixelSize: 11
                    opacity: 0.75
                    font.letterSpacing: 1
                    horizontalAlignment: Text.AlignHCenter
                    elide: Text.ElideRight
                }
            }
        }

        SystemClock {
            id: nothingClock
            precision: SystemClock.Seconds
        }

        Rectangle {
            id: metricsCard
            visible: Boolean(root.shellConfig.getSetting("nothingMetricsEnabled"))
            width: Math.min(parent.width * 0.42, 820)
            height: 220
            radius: 22
            color: Services.ShellConfig.bgCard
            border.width: 1
            border.color: Services.ShellConfig.borderSubtle
            anchors {
                right: parent.right
                bottom: parent.bottom
                rightMargin: Number(root.shellConfig.getSetting("widgetMargin"))
                bottomMargin: Number(root.shellConfig.getSetting("widgetMargin"))
            }

            Column {
                anchors.fill: parent
                anchors.margins: 22
                spacing: 16

                Repeater {
                    model: [
                        {
                            label: "CPU",
                            value: root.systemMetrics ? root.systemMetrics.cpuPercent : 0
                        },
                        {
                            label: "RAM",
                            value: root.systemMetrics ? root.systemMetrics.memoryPercent : 0
                        },
                        {
                            label: "BAT",
                            value: root.systemMetrics
                                ? root.systemMetrics.batteryPercent : 0
                        }
                    ]

                    delegate: Row {
                        id: metricRow
                        required property var modelData
                        width: parent.width
                        height: 36
                        spacing: 14

                        Text {
                            width: 42
                            anchors.verticalCenter: parent.verticalCenter
                            text: metricRow.modelData.label
                            color: Services.ShellConfig.textSecondary
                            font.family: "Red Hat Mono"
                            font.pixelSize: 10
                            font.weight: Font.Bold
                        }

                        Row {
                            anchors.verticalCenter: parent.verticalCenter
                            spacing: 5

                            Repeater {
                                model: 24
                                delegate: Rectangle {
                                    required property int index
                                    width: 7
                                    height: 7
                                    radius: 3
                                    color: index < Math.round(
                                        Math.max(0, Math.min(100,
                                            metricRow.modelData.value)) / 100 * 24)
                                        ? (metricRow.modelData.label === "BAT"
                                            ? Services.ShellConfig.accentColor : Services.ShellConfig.textPrimary)
                                        : Services.ShellConfig.bgHover
                                }
                            }
                        }

                        Text {
                            width: 48
                            anchors.verticalCenter: parent.verticalCenter
                            text: Math.round(metricRow.modelData.value) + "%"
                            color: Services.ShellConfig.textPrimary
                            font.family: "Red Hat Mono"
                            font.pixelSize: 10
                            horizontalAlignment: Text.AlignRight
                        }
                    }
                }

            }
        }

        Rectangle {
            id: mediaHitbox
            visible: Boolean(root.shellConfig.getSetting("nothingMediaEnabled"))
                && root.player !== null
            width: Math.min(parent.width * 0.36, 720)
            height: 142
            radius: 24
            color: Services.ShellConfig.bgCard
            border.width: 1
            border.color: Services.ShellConfig.borderSubtle
            anchors {
                right: parent.right
                bottom: metricsCard.top
                rightMargin: Number(root.shellConfig.getSetting("widgetMargin"))
                bottomMargin: 24
            }

            RowLayout {
                anchors.fill: parent
                anchors.margins: 16
                spacing: 16

                Rectangle {
                    id: albumCover
                    Layout.fillHeight: true
                    Layout.preferredWidth: Math.min(118, mediaHitbox.height - 32)
                    Layout.preferredHeight: mediaHitbox.height - 32
                    Layout.maximumWidth: 118
                    radius: 18
                    color: Services.ShellConfig.bgHover
                    clip: true

                    Image {
                        id: albumArt
                        anchors.fill: parent
                        source: root.artworkUrl
                        sourceSize: Qt.size(236, 236)
                        fillMode: Image.PreserveAspectCrop
                        asynchronous: true
                        cache: true
                        visible: status === Image.Ready
                    }

                    Text {
                        anchors.centerIn: parent
                        visible: albumArt.status !== Image.Ready
                        text: String.fromCodePoint(0xf0388)
                        color: Services.ShellConfig.accentColor
                        font.family: "Symbols Nerd Font"
                        font.pixelSize: 28
                    }
                }

                ColumnLayout {
                    Layout.fillWidth: true
                    Layout.fillHeight: true
                    spacing: 6

                    Text {
                        Layout.fillWidth: true
                        text: root.player && root.player.trackTitle
                            ? root.player.trackTitle : "Reproducción"
                        color: Services.ShellConfig.textPrimary
                        font.family: "Red Hat Text"
                        font.pixelSize: 12
                        font.weight: Font.Bold
                        elide: Text.ElideRight
                        maximumLineCount: 1
                    }

                    Text {
                        Layout.fillWidth: true
                        text: root.player ? (root.player.trackArtist || "Artista desconocido") : ""
                        color: Services.ShellConfig.textSecondary
                        font.family: "Red Hat Text"
                        font.pixelSize: 10
                        elide: Text.ElideRight
                        maximumLineCount: 1
                    }

                    Item {
                        Layout.fillWidth: true
                        Layout.preferredHeight: 6

                        Rectangle {
                            anchors.fill: parent
                            radius: 3
                            color: Services.ShellConfig.bgHover
                        }

                        Rectangle {
                            width: parent.width * root.trackProgress
                            height: parent.height
                            radius: 3
                            color: Services.ShellConfig.accentColor
                        }

                        MouseArea {
                            anchors.fill: parent
                            enabled: Boolean(root.player && root.player.canSeek
                                && root.player.length > 0)
                            onClicked: mouse => {
                                root.player.position = Math.max(0,
                                    Math.min(1, mouse.x / width)) * root.player.length;
                            }
                        }
                    }

                    RowLayout {
                        Layout.alignment: Qt.AlignHCenter
                        spacing: 16

                        Repeater {
                            model: [
                                { icon: "‹", action: "previous",
                                    enabled: Boolean(root.player && root.player.canGoPrevious) },
                                { icon: root.playerPlaying ? "Ⅱ" : "▶",
                                    action: "toggle",
                                    enabled: Boolean(root.player && root.player.canTogglePlaying) },
                                { icon: "›", action: "next",
                                    enabled: Boolean(root.player && root.player.canGoNext) }
                            ]

                            delegate: Rectangle {
                                required property var modelData
                                property bool hovered: false
                                Layout.preferredWidth: modelData.action === "toggle" ? 30 : 26
                                Layout.preferredHeight: modelData.action === "toggle" ? 30 : 26
                                radius: width / 2
                                color: modelData.action === "toggle"
                                    ? Services.ShellConfig.accentColor
                                    : (hovered
                                        ? Services.ShellConfig.accentWithAlpha(0.15)
                                        : "transparent")
                                opacity: modelData.enabled ? 1 : 0.45

                                Text {
                                    anchors.centerIn: parent
                                    text: modelData.icon
                                    color: modelData.action === "toggle"
                                        ? Services.ShellConfig.textOnAccent
                                        : Services.ShellConfig.textPrimary
                                    font.pixelSize: modelData.action === "toggle" ? 13 : 17
                                }

                                MouseArea {
                                    anchors.fill: parent
                                    enabled: modelData.enabled
                                    hoverEnabled: true
                                    cursorShape: Qt.PointingHandCursor
                                    onEntered: parent.hovered = true
                                    onExited: parent.hovered = false
                                    onClicked: {
                                        if (modelData.action === "previous")
                                            root.player.previous();
                                        else if (modelData.action === "next")
                                            root.player.next();
                                        else
                                            root.player.togglePlaying();
                                    }
                                }
                            }
                        }
                    }
                }
            }
        }

    }

    Components.WidgetEditOverlay {
        id: widgetEditor
        anchors.fill: parent
        z: 20
        active: root.editMode
        widgets: root.desktopWidgetList
        mediaService: root.mediaService
        systemMetrics: root.systemMetrics
        weatherService: root.weatherService
        onWidgetListChanged: {
            if (root.editMode)
                root.editingWidgets = widgetList;
        }
        onEditFinished: root.editFinished()
    }
}
