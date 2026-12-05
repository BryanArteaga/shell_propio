import QtQuick
import QtQuick.Effects
import QtQuick.Layouts
import Quickshell
import Quickshell.Wayland
import "../services" as Services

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
                    scale: 1,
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
                        scale: 1,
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
                        scale: 1,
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
                        scale: 1,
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
                ? root.wallpaperUrl(root.wallpaperService.transitionFromPath) : ""
            fillMode: root.wallpaperFillMode
            asynchronous: true
            cache: true
            smooth: true
            mipmap: true
        }

        Image {
            anchors.fill: parent
            source: root.wallpaperService
                ? root.wallpaperUrl(root.wallpaperService.transitionToPath) : ""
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

            function patternFor(character) {
                switch (character) {
                case "0": return "01110100011001110101110011000101110";
                case "1": return "00100011000010000100001000010001110";
                case "2": return "01110100010000100010001000100011111";
                case "3": return "11110000010000101110000010000111110";
                case "4": return "00010001100101010010111110001000010";
                case "5": return "11111100001000011110000010000111110";
                case "6": return "01110100001000011110100011000101110";
                case "7": return "11111000010001000100010000100001000";
                case "8": return "01110100011000101110100011000101110";
                case "9": return "01110100011000101111000010000101110";
                case ":": return "00000001000001000000001000001000000";
                default: return "00000000000000000000000000000000000";
                }
            }

            Text {
                text: "HORA LOCAL"
                color: Services.ShellConfig.accentColor
                font.family: "Red Hat Mono"
                font.pixelSize: 11
                font.weight: Font.Bold
                font.letterSpacing: 2.4
            }

            Item {
                id: dotClock
                property string digits: Qt.formatDateTime(nothingClock.date, "HH:mm")
                readonly property real cellSize: Math.min(20, clockCard.width / 25)
                x: 0
                y: 30
                width: 23 * cellSize + 16
                height: 7 * cellSize

                Repeater {
                    model: dotClock.digits.length

                    delegate: Item {
                        required property int index
                        readonly property string character: dotClock.digits.charAt(index)
                        readonly property string pattern: clockCard.patternFor(character)
                        x: index * (5 * dotClock.cellSize + 4)
                            - (index > 2 ? 2 * dotClock.cellSize : 0)
                        width: (character === ":" ? 3 : 5) * dotClock.cellSize
                        height: 7 * dotClock.cellSize

                        Repeater {
                            model: 35

                            delegate: Rectangle {
                                required property int index
                                readonly property int row: Math.floor(index / 5)
                                readonly property int column: index % 5
                                width: dotClock.cellSize * 0.52
                                height: width
                                radius: width / 2
                                x: column * dotClock.cellSize
                                    + (dotClock.cellSize - width) / 2
                                y: row * dotClock.cellSize
                                    + (dotClock.cellSize - height) / 2
                                visible: pattern.charAt(index) === "1"
                                color: character === ":"
                                    ? Services.ShellConfig.accentColor : Services.ShellConfig.textPrimary
                            }
                        }

                    }
                }
            }

            Text {
                y: dotClock.y + dotClock.height + 16
                text: root.spanishDate(nothingClock.date).toUpperCase()
                color: Services.ShellConfig.textSecondary
                font.family: "Red Hat Mono"
                font.pixelSize: 11
                font.letterSpacing: 2
            }

            Text {
                y: dotClock.y + dotClock.height + 62
                text: {
                    const hour = nothingClock.date.getHours();
                    if (hour < 12)
                        return "Buenos días.";
                    if (hour < 19)
                        return "Buenas tardes.";
                    return "Buenas noches.";
                }
                color: Services.ShellConfig.textPrimary
                font.family: "Red Hat Text"
                font.pixelSize: Math.min(56, clockCard.width * 0.09)
                font.weight: Font.Light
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
            id: mediaCard
            visible: Boolean(root.shellConfig.getSetting("nothingMediaEnabled"))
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

            Rectangle {
                id: vinyl
                width: 94
                height: 94
                radius: 47
                anchors {
                    left: parent.left
                    verticalCenter: parent.verticalCenter
                    leftMargin: 22
                }
                color: Services.ShellConfig.bgHover
                border.width: 1
                border.color: Services.ShellConfig.borderMuted

                Image {
                    id: albumArt
                    anchors.fill: parent
                    anchors.margins: 3
                    source: root.artworkUrl
                    fillMode: Image.PreserveAspectCrop
                    asynchronous: true
                    cache: true
                    visible: false
                    layer.enabled: true
                    layer.smooth: true
                }

                Rectangle {
                    id: albumMask
                    anchors.fill: albumArt
                    radius: width / 2
                    color: Services.ShellConfig.textPrimary
                    visible: false
                    layer.enabled: true
                    layer.smooth: true
                }

                MultiEffect {
                    anchors.fill: albumArt
                    source: albumArt
                    maskEnabled: true
                    maskSource: albumMask
                    maskThresholdMin: 0.5
                    maskSpreadAtMin: 1
                    maskSpreadAtMax: 1
                    visible: albumArt.status === Image.Ready
                }

                Text {
                    anchors.centerIn: parent
                    visible: !root.player || albumArt.status !== Image.Ready
                    text: String.fromCodePoint(0xf0388)
                    color: Services.ShellConfig.accentColor
                    font.family: "Symbols Nerd Font"
                    font.pixelSize: 22
                }
            }

            ColumnLayout {
                anchors {
                    left: vinyl.right
                    right: parent.right
                    verticalCenter: parent.verticalCenter
                    leftMargin: 22
                    rightMargin: 24
                }
                spacing: 5

                RowLayout {
                    Layout.fillWidth: true
                    spacing: 8

                    ColumnLayout {
                        Layout.fillWidth: true
                        spacing: 2

                        Text {
                            Layout.fillWidth: true
                            text: root.player && root.player.trackTitle
                                ? root.player.trackTitle : "Sin reproducción"
                            color: Services.ShellConfig.textPrimary
                            font.family: "Red Hat Mono"
                            font.pixelSize: 11
                            font.weight: Font.Bold
                            elide: Text.ElideRight
                        }

                        Text {
                            Layout.fillWidth: true
                            text: root.player
                                ? (root.player.trackArtist || "MPRIS") : "NOTHING PLAYER"
                            color: Services.ShellConfig.textSecondary
                            font.family: "Red Hat Mono"
                            font.pixelSize: 9
                            elide: Text.ElideRight
                        }
                    }

                    Text {
                        text: root.player && root.player.isPlaying
                            ? String.fromCodePoint(0xf03e4)
                            : String.fromCodePoint(0xf040a)
                        color: Services.ShellConfig.accentColor
                        font.family: "Symbols Nerd Font"
                        font.pixelSize: 15
                    }
                }

                Row {
                    Layout.fillWidth: true
                    spacing: 4

                    Repeater {
                        model: 30
                        delegate: Rectangle {
                            required property int index
                            width: 5
                            height: 3 + ((index * 7) % 8)
                            radius: 2
                            anchors.verticalCenter: parent.verticalCenter
                            color: index / 30 <= root.trackProgress
                                ? Services.ShellConfig.accentColor : Services.ShellConfig.borderMuted
                        }
                    }
                }
            }
        }

    }

    WidgetEditOverlay {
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
