import QtQuick
import QtQuick.Layouts
import Quickshell
import Quickshell.Services.Mpris
import "../services" as Services

Item {
    id: root

    property color textColor: Services.ShellConfig.textPrimary
    property color mutedColor: Services.ShellConfig.textSecondary
    property color separatorColor: Services.ShellConfig.borderMuted
    property color accentColor: Services.ShellConfig.accentColor
    property string fontFamily: "Red Hat Text"
    property string iconFontFamily: "Symbols Nerd Font"
    property var mediaService: null
    property bool clockVisible: true
    property bool compactMediaVisible: true

    signal dashboardRequested()
    signal mediaRequested()

    readonly property var activePlayer: mediaService ? mediaService.activePlayer : null

    readonly property bool isPlaying: activePlayer !== null
        && activePlayer.isPlaying

    readonly property bool showMedia: activePlayer !== null

    readonly property string trackDisplay: {
        if (!activePlayer)
            return "";
        const title = activePlayer.trackTitle ? activePlayer.trackTitle.trim() : "";
        if (title.length > 0)
            return title;
        return activePlayer.identity ? activePlayer.identity : "Reproduciendo";
    }

    implicitWidth: contentRow.implicitWidth
    implicitHeight: 34

    SystemClock {
        id: clock
        precision: SystemClock.Minutes
    }

    RowLayout {
        id: contentRow
        anchors.centerIn: parent
        spacing: 8

        Item {
            id: timeDateButton
            visible: root.clockVisible
            Layout.preferredWidth: timeDateRow.implicitWidth
            Layout.preferredHeight: 24

            RowLayout {
                id: timeDateRow
                anchors.centerIn: parent
                spacing: 8

                Text {
                    visible: root.clockVisible
                    text: Qt.formatDateTime(clock.date, "HH:mm")
                    color: root.textColor
                    font.family: root.fontFamily
                    font.pixelSize: 13
                    font.weight: Font.DemiBold
                }

                Text {
                    visible: root.clockVisible
                    text: "|"
                    color: root.separatorColor
                    font.family: root.fontFamily
                    font.pixelSize: 12
                }

                Text {
                    visible: root.clockVisible
                    text: Qt.formatDateTime(clock.date, "ddd, d MMM").replace(/\./g, "")
                    color: root.mutedColor
                    font.family: root.fontFamily
                    font.pixelSize: 12
                    font.weight: Font.Medium
                }
            }

            MouseArea {
                anchors.fill: parent
                cursorShape: Qt.PointingHandCursor
                onClicked: root.dashboardRequested()
            }
        }

        Text {
            id: mediaSeparator
            visible: root.showMedia && root.compactMediaVisible
            text: "|"
            color: root.separatorColor
            font.family: root.fontFamily
            font.pixelSize: 12
        }

        Item {
            id: mediaButton
            visible: root.showMedia && root.compactMediaVisible
            Layout.preferredWidth: mediaRow.implicitWidth
            Layout.preferredHeight: 24

            Row {
                id: mediaRow
                anchors.centerIn: parent
                spacing: 5

                Text {
                    anchors.verticalCenter: parent.verticalCenter
                    text: String.fromCodePoint(0xf0387)
                    color: root.accentColor
                    font.family: root.iconFontFamily
                    font.pixelSize: 13
                }

                Text {
                    anchors.verticalCenter: parent.verticalCenter
                    text: root.trackDisplay
                    color: root.textColor
                    font.family: root.fontFamily
                    font.pixelSize: 12
                    font.weight: Font.Medium
                    elide: Text.ElideRight
                    maximumLineCount: 1
                    width: Math.min(implicitWidth, 165)
                }
            }

            MouseArea {
                anchors.fill: parent
                hoverEnabled: true
                acceptedButtons: Qt.LeftButton | Qt.RightButton
                cursorShape: Qt.PointingHandCursor
                onClicked: mouse => {
                    if (mouse.button === Qt.LeftButton) {
                        root.mediaRequested();
                    } else if (mouse.button === Qt.RightButton
                            && root.activePlayer
                            && root.activePlayer.canTogglePlaying) {
                        root.activePlayer.togglePlaying();
                    }
                }
            }

            WheelHandler {
                onWheel: event => {
                    const delta = event.angleDelta.y !== 0
                        ? event.angleDelta.y : event.pixelDelta.y;
                    if (delta === 0 || !root.activePlayer)
                        return;
                    if (delta > 0 && root.activePlayer.canGoPrevious)
                        root.activePlayer.previous();
                    else if (delta < 0 && root.activePlayer.canGoNext)
                        root.activePlayer.next();
                    event.accepted = true;
                }
            }
        }
    }
}
