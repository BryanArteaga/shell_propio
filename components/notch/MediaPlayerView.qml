import QtQuick
import QtQuick.Effects
import QtQuick.Layouts
import Quickshell.Services.Mpris
import Quickshell.Widgets
import "../../services" as Services

Item {
    id: root

    property var mediaService: null
    property var selectedPlayer: null
    property bool active: false
    property bool showProgress: true
    property color textColor: Services.ShellConfig.textPrimary
    property color mutedColor: Services.ShellConfig.textSecondary
    property color accentColor: Services.ShellConfig.accentColor
    property string fontFamily: "Red Hat Text"
    property string iconFontFamily: "Symbols Nerd Font"
    property real spectrumPhase: 0
    property real displayedPosition: player ? player.position : 0
    property bool pointerInside: false

    readonly property var players: mediaService ? mediaService.players : []
    readonly property var player: {
        if (selectedPlayer && root.players.indexOf(selectedPlayer) >= 0)
            return selectedPlayer;
        return mediaService ? mediaService.activePlayer : null;
    }
    readonly property string artworkUrl: root.mediaService && root.player
        ? root.mediaService.artworkUrl(root.player) : ""
    readonly property bool playing: root.player
        && root.player.playbackState === MprisPlaybackState.Playing

    implicitWidth: 600
    implicitHeight: 202

    function seekTo(x) {
        if (!root.player || !root.player.canSeek || root.player.length <= 0)
            return;
        const fraction = Math.max(0, Math.min(1, x / progressTrack.width));
        root.displayedPosition = root.player.length * fraction;
        root.player.position = root.displayedPosition;
    }

    function formatTime(seconds) {
        const value = Math.max(0, Math.floor(seconds || 0));
        return Math.floor(value / 60) + ":" + String(value % 60).padStart(2, "0");
    }

    HoverHandler {
        onHoveredChanged: root.pointerInside = hovered
    }

    WheelHandler {
        onWheel: event => {
            const delta = event.angleDelta.y !== 0
                ? event.angleDelta.y : event.pixelDelta.y;
            if (delta === 0 || !root.player)
                return;
            if (delta > 0 && root.player.canGoPrevious)
                root.player.previous();
            else if (delta < 0 && root.player.canGoNext)
                root.player.next();
            event.accepted = true;
        }
    }

    NumberAnimation on spectrumPhase {
        from: 0
        to: Math.PI * 2
        duration: 1500
        loops: Animation.Infinite
        running: root.active && root.playing
    }

    onPlayerChanged: {
        displayedPosition = player ? player.position : 0;
        if (root.active && root.mediaService)
            root.mediaService.requestArtwork(root.player);
    }

    onActiveChanged: {
        if (root.active && root.mediaService)
            root.mediaService.requestArtwork(root.player);
    }

    Connections {
        target: root.player
        function onPositionChanged() {
            if (root.player)
                root.displayedPosition = root.player.position;
        }
        function onTrackArtUrlChanged() {
            if (root.active && root.mediaService)
                root.mediaService.requestArtwork(root.player);
        }
    }

    Timer {
        interval: 1000
        repeat: true
        running: root.active && root.playing
        onTriggered: {
            if (!root.player)
                return;
            root.displayedPosition = root.player.length > 0
                ? Math.min(root.player.length, root.displayedPosition + 1)
                : root.displayedPosition + 1;
        }
    }

    RowLayout {
        anchors.fill: parent
        anchors.leftMargin: 8
        anchors.rightMargin: 8
        spacing: 20

        Item {
            Layout.preferredWidth: 156
            Layout.minimumWidth: 156
            Layout.maximumWidth: 156
            Layout.fillHeight: true

            Repeater {
                model: 24
                delegate: Rectangle {
                    id: spectrumBar
                    required property int index
                    x: (parent.width - width) / 2
                    y: parent.height / 2 - 70 - height
                    width: 3
                    height: root.playing
                        ? 4 + 4 * (0.5 + 0.5 * Math.sin(root.spectrumPhase + index * 0.55)) : 3
                    radius: 2
                    color: root.accentColor
                    opacity: root.playing ? 0.9 : 0.42
                    transform: Rotation {
                        origin.x: spectrumBar.width / 2
                        origin.y: 70 + spectrumBar.height
                        angle: spectrumBar.index * 15
                    }

                    Behavior on height {
                        NumberAnimation { duration: 120 }
                    }
                }
            }

            Image {
                id: artworkImage
                anchors.centerIn: parent
                width: 120
                height: 120
                visible: false
                asynchronous: true
                sourceSize: Qt.size(240, 240)
                fillMode: Image.PreserveAspectCrop
                source: root.artworkUrl
                layer.enabled: true
                layer.smooth: true
            }

            Rectangle {
                id: artworkMask
                anchors.centerIn: parent
                width: 120
                height: 120
                radius: 60
                color: Services.ShellConfig.textPrimary
                visible: false
                layer.enabled: true
                layer.smooth: true
            }

            MultiEffect {
                anchors.centerIn: parent
                width: 120
                height: 120
                source: artworkImage
                maskEnabled: true
                maskSource: artworkMask
                maskThresholdMin: 0.5
                maskSpreadAtMin: 1
                maskSpreadAtMax: 1
                visible: root.artworkUrl !== ""
                    && artworkImage.status === Image.Ready
            }

            Text {
                anchors.centerIn: parent
                visible: root.artworkUrl === "" || artworkImage.status !== Image.Ready
                text: String.fromCodePoint(0xf0388)
                color: root.accentColor
                font.family: root.iconFontFamily
                font.pixelSize: 36
            }
        }

        ColumnLayout {
            Layout.fillWidth: true
            Layout.fillHeight: true
            spacing: 4

            Item { Layout.fillHeight: true }

            Text {
                Layout.fillWidth: true
                text: root.player && root.player.trackTitle
                    ? root.player.trackTitle : "Sin reproducción"
                color: root.textColor
                font.family: root.fontFamily
                font.pixelSize: 16
                font.weight: Font.Bold
                elide: Text.ElideRight
            }

            Text {
                Layout.fillWidth: true
                text: root.player ? (root.player.trackArtist || "Artista desconocido") : "MPRIS"
                color: root.mutedColor
                font.family: root.fontFamily
                font.pixelSize: 13
                elide: Text.ElideRight
            }

            Text {
                Layout.fillWidth: true
                text: root.player ? (root.player.trackAlbum || "Álbum desconocido") : ""
                color: Services.ShellConfig.textSecondary
                font.family: root.fontFamily
                font.pixelSize: 11
                elide: Text.ElideRight
            }

            Item {
                Layout.fillWidth: true
                Layout.preferredHeight: 10
                visible: root.showProgress

                Rectangle {
                    id: progressTrack
                    anchors {
                        left: parent.left
                        right: parent.right
                        verticalCenter: parent.verticalCenter
                    }
                    height: 4
                    radius: 2
                    color: Services.ShellConfig.borderMuted

                    Rectangle {
                        width: progressTrack.width * (root.player && root.player.length > 0
                            ? Math.max(0, Math.min(1, root.displayedPosition / root.player.length)) : 0)
                        height: parent.height
                        radius: 2
                        color: root.accentColor
                    }

                    MouseArea {
                        anchors {
                            fill: parent
                            margins: -5
                        }
                        enabled: root.player !== null && root.player.canSeek
                        cursorShape: enabled ? Qt.PointingHandCursor : Qt.ArrowCursor
                        onPressed: mouse => root.seekTo(mouse.x - 5)
                        onPositionChanged: mouse => {
                            if (pressed)
                                root.seekTo(mouse.x - 5);
                        }
                    }
                }
            }

            RowLayout {
                Layout.fillWidth: true
                Text {
                    text: root.player ? root.formatTime(root.displayedPosition) : "0:00"
                    color: Services.ShellConfig.textSecondary
                    font.family: root.fontFamily
                    font.pixelSize: 9
                }
                Item { Layout.fillWidth: true }
                Text {
                    text: root.player ? root.formatTime(root.player.length) : "0:00"
                    color: Services.ShellConfig.textSecondary
                    font.family: root.fontFamily
                    font.pixelSize: 9
                }
            }

            RowLayout {
                Layout.fillWidth: true
                Layout.preferredHeight: 40
                Layout.alignment: Qt.AlignHCenter
                spacing: 24

                Text {
                    text: String.fromCodePoint(0xf04ae)
                    color: root.player && root.player.canGoPrevious ? root.textColor : Services.ShellConfig.textSecondary
                    font.family: root.iconFontFamily
                    font.pixelSize: 18
                    MouseArea {
                        anchors.fill: parent
                        anchors.margins: -8
                        enabled: root.player !== null && root.player.canGoPrevious
                        cursorShape: enabled ? Qt.PointingHandCursor : Qt.ArrowCursor
                        onClicked: root.player.previous()
                    }
                }

                Rectangle {
                    Layout.preferredWidth: 40
                    Layout.preferredHeight: 40
                    radius: 20
                    color: root.accentColor

                    Text {
                        anchors.centerIn: parent
                        text: root.playing
                            ? String.fromCodePoint(0xf03e4) : String.fromCodePoint(0xf040a)
                        color: Services.ShellConfig.bgPrimary
                        font.family: root.iconFontFamily
                        font.pixelSize: 19
                    }

                    MouseArea {
                        anchors.fill: parent
                        enabled: root.player !== null && root.player.canTogglePlaying
                        cursorShape: enabled ? Qt.PointingHandCursor : Qt.ArrowCursor
                        onClicked: root.player.togglePlaying()
                    }
                }

                Text {
                    text: String.fromCodePoint(0xf04ad)
                    color: root.player && root.player.canGoNext ? root.textColor : Services.ShellConfig.textSecondary
                    font.family: root.iconFontFamily
                    font.pixelSize: 18
                    MouseArea {
                        anchors.fill: parent
                        anchors.margins: -8
                        enabled: root.player !== null && root.player.canGoNext
                        cursorShape: enabled ? Qt.PointingHandCursor : Qt.ArrowCursor
                        onClicked: root.player.next()
                    }
                }
            }

            ListView {
                Layout.fillWidth: true
                Layout.preferredHeight: 22
                orientation: ListView.Horizontal
                spacing: 6
                clip: true
                model: root.players

                delegate: Rectangle {
                    id: playerPill
                    required property var modelData
                    width: playerName.implicitWidth + 18
                    height: 21
                    radius: 11
                    color: root.player === playerPill.modelData
                        ? Services.ShellConfig.accentWithAlpha(0.1333)
                        : Services.ShellConfig.bgCard
                    border.width: 1
                    border.color: root.player === playerPill.modelData ? root.accentColor : Services.ShellConfig.borderSubtle

                    Text {
                        id: playerName
                        anchors.centerIn: parent
                        text: playerPill.modelData.identity || playerPill.modelData.desktopEntry || "MPRIS"
                        color: root.player === playerPill.modelData ? root.accentColor : root.mutedColor
                        font.family: root.fontFamily
                        font.pixelSize: 9
                        elide: Text.ElideRight
                    }

                    MouseArea {
                        anchors.fill: parent
                        cursorShape: Qt.PointingHandCursor
                        onClicked: root.selectedPlayer = playerPill.modelData
                    }
                }
            }

            Item { Layout.fillHeight: true }
        }
    }
}
