import QtQuick
import QtQuick.Layouts
import Quickshell
import Quickshell.Widgets
import ".." as Components
import "../../services" as Services

Item {
    id: root

    property var metrics: null
    property var mediaService: null
    property bool active: false
    property color textColor: Services.ShellConfig.textPrimary
    property color mutedColor: Services.ShellConfig.textSecondary
    property color accentColor: Services.ShellConfig.accentColor
    property string fontFamily: "Red Hat Text"
    property string iconFontFamily: "Symbols Nerd Font"
    readonly property string userIconPath: "file:///var/lib/AccountsService/icons/"
        + (Quickshell.env("USER") || "")
    readonly property string userInitial: String(Quickshell.env("USER") || "U").charAt(0).toUpperCase()

    readonly property var player: mediaService ? mediaService.activePlayer : null
    readonly property string artworkUrl: root.player && root.mediaService
        ? root.mediaService.artworkUrl(root.player) : ""

    function requestArtwork() {
        if (root.active && root.mediaService)
            root.mediaService.requestArtwork(root.player);
    }

    function localizedUptime(value) {
        return String(value || "")
            .replace(/(\d+)m\b/g, "$1 min")
            .replace(/(\d+)h\b/g, "$1 h")
            .replace(/(\d+)d\b/g, "$1 d")
            .replace(/\bminutes?\b/gi, "min")
            .replace(/\bhours?\b/gi, "h")
            .replace(/\bdays?\b/gi, "d");
    }

    onActiveChanged: root.requestArtwork()
    onPlayerChanged: root.requestArtwork()

    Connections {
        target: root.player
        function onTrackArtUrlChanged() {
            root.requestArtwork();
        }
    }

    RowLayout {
        anchors.fill: parent
        spacing: 12

        Components.CalendarView {
            Layout.fillWidth: true
            Layout.fillHeight: true
            Layout.minimumWidth: 0
            textColor: root.textColor
            mutedColor: root.mutedColor
            accentColor: root.accentColor
            fontFamily: root.fontFamily
            iconFontFamily: root.iconFontFamily
        }

        ColumnLayout {
            Layout.preferredWidth: 220
            Layout.minimumWidth: 220
            Layout.maximumWidth: 220
            Layout.fillHeight: true
            spacing: 12

            Rectangle {
                Layout.fillWidth: true
                Layout.preferredHeight: 86
                Layout.minimumHeight: 86
                Layout.maximumHeight: 86
                radius: 16
                color: Services.ShellConfig.bgCard
                border.width: 1
                border.color: Services.ShellConfig.borderSubtle

                RowLayout {
                    anchors.fill: parent
                    anchors.margins: 10
                    spacing: 12

                    ClippingRectangle {
                        Layout.preferredWidth: 58
                        Layout.preferredHeight: 58
                        radius: 29
                        color: Services.ShellConfig.bgHover
                        border.width: 1
                        border.color: Services.ShellConfig.borderSubtle

                        Image {
                            id: profilePhoto
                            anchors.fill: parent
                            source: root.userIconPath
                            sourceSize: Qt.size(116, 116)
                            fillMode: Image.PreserveAspectCrop
                            asynchronous: true
                            cache: true
                            visible: status === Image.Ready
                        }

                        Text {
                            anchors.centerIn: parent
                            visible: profilePhoto.status !== Image.Ready
                            text: root.userInitial
                            color: root.accentColor
                            font.family: root.fontFamily
                            font.pixelSize: 22
                            font.weight: Font.Bold
                        }
                    }

                    ColumnLayout {
                        Layout.fillWidth: true
                        Layout.alignment: Qt.AlignVCenter
                        spacing: 2

                        Text {
                            Layout.fillWidth: true
                            text: "Brste"
                            color: root.textColor
                            font.family: root.fontFamily
                            font.pixelSize: 13
                            font.weight: Font.Bold
                            elide: Text.ElideRight
                        }

                        Text {
                            Layout.fillWidth: true
                            text: "Void Linux"
                            color: root.mutedColor
                            font.family: root.fontFamily
                            font.pixelSize: 10
                            elide: Text.ElideRight
                        }

                        Text {
                            Layout.fillWidth: true
                            text: root.metrics && root.metrics.uptime.length > 0
                                ? "Activo " + root.localizedUptime(root.metrics.uptime)
                                : "Activo · calculando…"
                            color: root.accentColor
                            font.family: root.fontFamily
                            font.pixelSize: 9
                            elide: Text.ElideRight
                        }
                    }
                }
            }

            Rectangle {
                Layout.fillWidth: true
                Layout.fillHeight: true
                radius: 16
                color: Services.ShellConfig.bgCard
                border.width: 1
                border.color: Services.ShellConfig.borderSubtle

                RowLayout {
                    anchors.fill: parent
                    anchors.margins: 12
                    spacing: 10

                    Rectangle {
                        Layout.preferredWidth: 64
                        Layout.preferredHeight: 64
                        radius: 10
                        color: Services.ShellConfig.bgHover
                        border.width: 1
                        border.color: Services.ShellConfig.borderSubtle

                        Text {
                            anchors.centerIn: parent
                            visible: root.artworkUrl === ""
                            text: String.fromCodePoint(0xf0388)
                            color: root.accentColor
                            font.family: root.iconFontFamily
                            font.pixelSize: 16
                        }

                        ClippingRectangle {
                            anchors.fill: parent
                            radius: 10
                            color: "transparent"
                            visible: root.artworkUrl !== ""

                            Image {
                                anchors.fill: parent
                                source: root.artworkUrl
                                sourceSize: Qt.size(128, 128)
                                fillMode: Image.PreserveAspectCrop
                                asynchronous: true
                            }
                        }
                    }

                    ColumnLayout {
                        Layout.fillWidth: true
                        Layout.fillHeight: true
                        Layout.alignment: Qt.AlignVCenter
                        spacing: 3

                        Text {
                            Layout.fillWidth: true
                            text: root.player && root.player.trackTitle
                                ? root.player.trackTitle : "Sin reproducción"
                            color: root.textColor
                            font.family: root.fontFamily
                            font.pixelSize: 10
                            font.weight: Font.DemiBold
                            elide: Text.ElideRight
                        }

                        Text {
                            Layout.fillWidth: true
                            text: root.player ? (root.player.trackArtist || "Artista desconocido") : "MPRIS"
                            color: root.mutedColor
                            font.family: root.fontFamily
                            font.pixelSize: 8
                            elide: Text.ElideRight
                        }

                        RowLayout {
                            Layout.fillWidth: true
                            Layout.alignment: Qt.AlignHCenter
                            spacing: 15

                            Text {
                                text: String.fromCodePoint(0xf04ae)
                                color: root.player && root.player.canGoPrevious
                                    ? root.textColor : root.mutedColor
                                font.family: root.iconFontFamily
                                font.pixelSize: 13
                                MouseArea {
                                    anchors.fill: parent
                                    anchors.margins: -5
                                    enabled: root.player !== null && root.player.canGoPrevious
                                    cursorShape: enabled ? Qt.PointingHandCursor : Qt.ArrowCursor
                                    onClicked: root.player.previous()
                                }
                            }

                            Text {
                                text: root.player && root.player.isPlaying
                                    ? String.fromCodePoint(0xf03e4) : String.fromCodePoint(0xf040a)
                                color: root.accentColor
                                font.family: root.iconFontFamily
                                font.pixelSize: 15
                                MouseArea {
                                    anchors.fill: parent
                                    anchors.margins: -5
                                    enabled: root.player !== null && root.player.canTogglePlaying
                                    cursorShape: enabled ? Qt.PointingHandCursor : Qt.ArrowCursor
                                    onClicked: root.player.togglePlaying()
                                }
                            }

                            Text {
                                text: String.fromCodePoint(0xf04ad)
                                color: root.player && root.player.canGoNext
                                    ? root.textColor : root.mutedColor
                                font.family: root.iconFontFamily
                                font.pixelSize: 13
                                MouseArea {
                                    anchors.fill: parent
                                    anchors.margins: -5
                                    enabled: root.player !== null && root.player.canGoNext
                                    cursorShape: enabled ? Qt.PointingHandCursor : Qt.ArrowCursor
                                    onClicked: root.player.next()
                                }
                            }
                        }
                    }
                }
            }
        }
    }
}
