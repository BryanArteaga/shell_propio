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
    property int marqueeContainerWidth: 125

    signal dashboardRequested()
    signal mediaRequested()

    readonly property var activePlayer: mediaService ? mediaService.activePlayer : null

    readonly property bool isPlaying: activePlayer !== null
        && activePlayer.playbackState === MprisPlaybackState.Playing

    readonly property bool showMedia: root.isPlaying

    readonly property string trackDisplay: {
        if (!activePlayer)
            return "";
        const title = activePlayer.trackTitle ? activePlayer.trackTitle.trim() : "";
        if (title.length > 0)
            return title;
        return activePlayer.identity ? activePlayer.identity : "Reproduciendo";
    }

    function spanishDate(date) {
        const weekdays = [
            "domingo", "lunes", "martes", "miércoles",
            "jueves", "viernes", "sábado"
        ];
        const months = [
            "ene", "feb", "mar", "abr", "may", "jun",
            "jul", "ago", "sep", "oct", "nov", "dic"
        ];
        const weekday = weekdays[date.getDay()];
        const month = months[date.getMonth()];
        return weekday.charAt(0).toUpperCase() + weekday.slice(1)
            + ", " + date.getDate() + " "
            + month.charAt(0).toUpperCase() + month.slice(1);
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
                    text: root.spanishDate(clock.date)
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
            Layout.preferredWidth: root.marqueeContainerWidth + 18
            Layout.preferredHeight: 24
            clip: true

            Row {
                id: mediaRow
                anchors.fill: parent
                spacing: 5

                Text {
                    anchors.verticalCenter: parent.verticalCenter
                    text: String.fromCodePoint(0xf0387)
                    color: root.accentColor
                    font.family: root.iconFontFamily
                    font.pixelSize: 13
                }

                Item {
                    id: titleViewport
                    width: root.marqueeContainerWidth
                    height: parent.height
                    anchors.verticalCenter: parent.verticalCenter
                    clip: true

                    TextMetrics {
                        id: titleMetrics
                        font: titleMeasureText.font
                        text: root.trackDisplay
                    }

                    TextMetrics {
                        id: separatorMetrics
                        font: titleMeasureText.font
                        text: "   •   "
                    }

                    Text {
                        id: titleMeasureText
                        visible: false
                        text: root.trackDisplay
                        font.family: root.fontFamily
                        font.pixelSize: 12
                        font.weight: Font.Medium
                    }

                    readonly property real cycleWidth: titleRepeater.count >= 2
                        && titleRepeater.itemAt(0) && titleRepeater.itemAt(1)
                        ? titleRepeater.itemAt(0).implicitWidth
                            + titleRepeater.itemAt(1).implicitWidth
                        : titleMetrics.width + separatorMetrics.width
                    readonly property bool overflows: titleMetrics.width > width

                    Connections {
                        target: root
                        function onTrackDisplayChanged() {
                            if (titleMarquee.running)
                                titleMarquee.restart();
                        }
                    }

                    Row {
                        id: titleText
                        x: titleViewport.overflows ? 0
                            : Math.max(0, (titleViewport.width - titleMetrics.width) / 2)
                        anchors.verticalCenter: parent.verticalCenter
                        spacing: 0

                        Repeater {
                            id: titleRepeater
                            model: titleViewport.overflows ? 4 : 1

                            delegate: Text {
                                required property int index
                                text: index % 2 === 0
                                    ? root.trackDisplay : "   •   "
                                color: index % 2 === 0
                                    ? root.textColor : root.separatorColor
                                font.family: root.fontFamily
                                font.pixelSize: 12
                                font.weight: Font.Medium
                                maximumLineCount: 1
                            }
                        }
                    }

                    NumberAnimation {
                        id: titleMarquee
                        target: titleText
                        property: "x"
                        running: root.isPlaying && titleViewport.overflows
                        loops: Animation.Infinite
                        from: 0
                        to: -titleViewport.cycleWidth
                        duration: Math.max(1, titleViewport.cycleWidth / 32 * 1000)
                        easing.type: Easing.Linear
                    }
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
