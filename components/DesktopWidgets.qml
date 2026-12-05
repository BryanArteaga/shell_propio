import QtQuick
import QtQuick.Effects
import QtQuick.Layouts
import Quickshell
import Quickshell.Wayland

PanelWindow {
    id: root

    required property var shellConfig
    required property var depthService
    required property var mediaService
    required property var systemMetrics

    readonly property string style: root.shellConfig
        ? root.shellConfig.widgetsStyle : "off"
    readonly property var player: root.mediaService ? root.mediaService.activePlayer : null
    readonly property string artworkUrl: root.player && root.mediaService
        ? root.mediaService.artworkUrl(root.player) : ""
    readonly property real trackProgress: root.player && root.player.length > 0
        ? Math.max(0, Math.min(1, root.player.position / root.player.length)) : 0

    function requestArtwork() {
        if (root.style === "nothing" && root.mediaService)
            root.mediaService.requestArtwork(root.player);
    }

    onStyleChanged: root.requestArtwork()
    onPlayerChanged: root.requestArtwork()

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
    visible: root.style !== "off"

    WlrLayershell.namespace: "shell-propio-desktop-widgets"
    WlrLayershell.layer: WlrLayer.Background
    WlrLayershell.keyboardFocus: WlrKeyboardFocus.None

    mask: Region {}

    Image {
        id: wallpaperLayer
        anchors.fill: parent
        source: root.style === "depth"
            ? root.wallpaperUrl(root.depthService ? root.depthService.wallpaperPath : "") : ""
        fillMode: Image.PreserveAspectCrop
        asynchronous: true
        cache: true
        smooth: true
        mipmap: true
        visible: root.style === "depth"
    }

    Item {
        id: depthClock
        visible: root.style === "depth"
        anchors.horizontalCenter: parent.horizontalCenter
        y: parent.height * 0.14
        width: 680
        height: 205

        Column {
            anchors.centerIn: parent
            spacing: -8

            Text {
                id: depthDate
                width: parent.width
                text: root.spanishDate(depthClockSource.date)
                color: "#cdd6f4"
                font.family: "Red Hat Text"
                font.pixelSize: 18
                font.weight: Font.Medium
                horizontalAlignment: Text.AlignHCenter
            }

            Text {
                id: depthTime
                width: parent.width
                text: Qt.formatDateTime(depthClockSource.date, "HH:mm")
                color: "#ffffff"
                font.family: "Red Hat Text"
                font.pixelSize: 135
                font.weight: Font.ExtraBold
                horizontalAlignment: Text.AlignHCenter
                style: Text.Outline
                styleColor: "#66000000"
            }
        }
    }

    SystemClock {
        id: depthClockSource
        precision: SystemClock.Minutes
    }

    Image {
        id: depthSubject
        anchors.fill: parent
        source: root.style === "depth"
            ? root.wallpaperUrl(root.depthService ? root.depthService.maskPath : "") : ""
        fillMode: Image.PreserveAspectCrop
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

        Rectangle {
            id: clockCard
            x: 48
            y: 48
            width: 286
            height: 154
            radius: 22
            color: "#0d0e14"
            border.width: 1
            border.color: "#1a1b26"

            Text {
                anchors {
                    left: parent.left
                    top: parent.top
                    leftMargin: 20
                    topMargin: 17
                }
                text: "LOCAL TIME"
                color: "#cba6f7"
                font.family: "Red Hat Mono"
                font.pixelSize: 9
                font.weight: Font.Bold
                font.letterSpacing: 1.4
            }

            Repeater {
                model: 20

                delegate: Rectangle {
                    required property int index
                    readonly property real angle: (index / 20) * Math.PI * 2 - Math.PI / 2
                    width: 4
                    height: 4
                    radius: 2
                    x: 244 + Math.cos(angle) * 13 - width / 2
                    y: 27 + Math.sin(angle) * 13 - height / 2
                    color: index < Math.round(nothingClock.date.getSeconds() / 3)
                        ? "#cba6f7" : "#343543"
                }
            }

            Text {
                anchors {
                    left: parent.left
                    top: parent.top
                    leftMargin: 18
                    topMargin: 43
                }
                text: Qt.formatDateTime(nothingClock.date, "HH:mm:ss")
                color: "#cdd6f4"
                font.family: "Red Hat Mono"
                font.pixelSize: 43
                font.weight: Font.Medium
                font.letterSpacing: -2
            }

            Text {
                anchors {
                    left: parent.left
                    bottom: parent.bottom
                    leftMargin: 20
                    bottomMargin: 16
                }
                text: root.spanishDate(nothingClock.date)
                color: "#9aa0b0"
                font.family: "Red Hat Mono"
                font.pixelSize: 10
            }
        }

        SystemClock {
            id: nothingClock
            precision: SystemClock.Seconds
        }

        Rectangle {
            id: metricsCard
            x: 48
            y: clockCard.y + clockCard.height + 12
            width: 286
            height: 178
            radius: 22
            color: "#0d0e14"
            border.width: 1
            border.color: "#1a1b26"

            Column {
                anchors.fill: parent
                anchors.margins: 17
                spacing: 13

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
                        height: 32
                        spacing: 8

                        Text {
                            width: 34
                            anchors.verticalCenter: parent.verticalCenter
                            text: metricRow.modelData.label
                            color: "#9aa0b0"
                            font.family: "Red Hat Mono"
                            font.pixelSize: 10
                            font.weight: Font.Bold
                        }

                        Row {
                            anchors.verticalCenter: parent.verticalCenter
                            spacing: 4

                            Repeater {
                                model: 12
                                delegate: Rectangle {
                                    required property int index
                                    width: 9
                                    height: 15
                                    radius: 3
                                    color: index < Math.round(
                                        Math.max(0, Math.min(100,
                                            metricRow.modelData.value)) / 100 * 12)
                                        ? "#cba6f7" : "#292b38"
                                }
                            }
                        }

                        Text {
                            width: 43
                            anchors.verticalCenter: parent.verticalCenter
                            text: Math.round(metricRow.modelData.value) + "%"
                            color: "#cdd6f4"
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
            width: 390
            height: 86
            radius: 24
            color: "#0d0e14"
            border.width: 1
            border.color: "#1a1b26"
            anchors {
                left: parent.left
                bottom: parent.bottom
                leftMargin: 48
                bottomMargin: 48
            }

            Rectangle {
                id: vinyl
                width: 58
                height: 58
                radius: 29
                anchors {
                    left: parent.left
                    verticalCenter: parent.verticalCenter
                    leftMargin: 14
                }
                color: "#161722"
                border.width: 1
                border.color: "#292b38"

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
                    color: "#ffffff"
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
                    color: "#cba6f7"
                    font.family: "Symbols Nerd Font"
                    font.pixelSize: 22
                }
            }

            ColumnLayout {
                anchors {
                    left: vinyl.right
                    right: parent.right
                    verticalCenter: parent.verticalCenter
                    leftMargin: 13
                    rightMargin: 16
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
                            color: "#cdd6f4"
                            font.family: "Red Hat Mono"
                            font.pixelSize: 11
                            font.weight: Font.Bold
                            elide: Text.ElideRight
                        }

                        Text {
                            Layout.fillWidth: true
                            text: root.player
                                ? (root.player.trackArtist || "MPRIS") : "NOTHING PLAYER"
                            color: "#9aa0b0"
                            font.family: "Red Hat Mono"
                            font.pixelSize: 9
                            elide: Text.ElideRight
                        }
                    }

                    Text {
                        text: root.player && root.player.isPlaying
                            ? String.fromCodePoint(0xf03e4)
                            : String.fromCodePoint(0xf040a)
                        color: "#cba6f7"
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
                                ? "#cba6f7" : "#343543"
                        }
                    }
                }
            }
        }
    }
}
