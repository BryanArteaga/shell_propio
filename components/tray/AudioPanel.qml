import QtQuick
import QtQuick.Layouts
import Quickshell
import Quickshell.Io
import "../" as Components
import "../../services" as Services

Item {
    id: panelRoot

    required property var tray
    required property Item anchorItem

    Components.NotchPopover {
        id: audioPopup
        open: tray.audioMenuOpen
        parentWindow: tray.parentWindow
        anchorItem: panelRoot.anchorItem
        isBottom: tray.shellConfig && tray.shellConfig.getSetting("barPosition") === "bottom"
        grabFocus: true
        panelWidth: 320
        panelHeight: tray.audioMenuMode === "sink" ? 420 : 308
        onCloseRequested: tray.audioMenuMode = ""

        readonly property bool isSink: tray.audioMenuMode === "sink"
        readonly property var deviceModel: isSink ? tray.audioSinks : tray.audioSources
        readonly property int sliderMax: isSink
            ? (tray.shellConfig ? Number(tray.shellConfig.getSetting("volumeLimit")) : 150)
            : 100
        readonly property int sliderValue: isSink ? tray.volumePercent : tray.micPercent
        readonly property bool sliderMuted: isSink ? tray.volumeMuted : tray.micMuted

        ColumnLayout {
            anchors.fill: parent
            spacing: 10

            // Segmented Switcher: Salida | Entrada
            Rectangle {
                Layout.fillWidth: true
                Layout.preferredHeight: 32
                radius: 16
                color: Services.ShellConfig.bgCard
                border.width: 1
                border.color: Services.ShellConfig.borderSubtle

                RowLayout {
                    anchors.fill: parent
                    anchors.margins: 3
                    spacing: 4

                    Rectangle {
                        Layout.fillWidth: true
                        Layout.fillHeight: true
                        radius: 13
                        color: audioPopup.isSink ? tray.accentColor : "transparent"

                        Row {
                            anchors.centerIn: parent
                            spacing: 5
                            Text {
                                anchors.verticalCenter: parent.verticalCenter
                                text: String.fromCodePoint(0xf057e)
                                color: audioPopup.isSink ? Services.ShellConfig.textOnAccent : tray.mutedColor
                                font.family: tray.iconFontFamily
                                font.pixelSize: 13
                            }
                            Text {
                                anchors.verticalCenter: parent.verticalCenter
                                text: "Salida"
                                color: audioPopup.isSink ? Services.ShellConfig.textOnAccent : tray.textColor
                                font.family: tray.fontFamily
                                font.pixelSize: 11
                                font.weight: audioPopup.isSink ? Font.Bold : Font.Medium
                            }
                        }

                        MouseArea {
                            anchors.fill: parent
                            cursorShape: Qt.PointingHandCursor
                            onClicked: {
                                tray.audioMenuMode = "sink";
                                tray.refreshAudioDevices();
                                tray.audioSinkPanelView = "apps";
                                tray.refreshAppVolumes();
                            }
                        }
                    }

                    Rectangle {
                        Layout.fillWidth: true
                        Layout.fillHeight: true
                        radius: 13
                        color: !audioPopup.isSink ? tray.accentColor : "transparent"

                        Row {
                            anchors.centerIn: parent
                            spacing: 5
                            Text {
                                anchors.verticalCenter: parent.verticalCenter
                                text: String.fromCodePoint(0xf036c)
                                color: !audioPopup.isSink ? Services.ShellConfig.textOnAccent : tray.mutedColor
                                font.family: tray.iconFontFamily
                                font.pixelSize: 13
                            }
                            Text {
                                anchors.verticalCenter: parent.verticalCenter
                                text: "Micrófono"
                                color: !audioPopup.isSink ? Services.ShellConfig.textOnAccent : tray.textColor
                                font.family: tray.fontFamily
                                font.pixelSize: 11
                                font.weight: !audioPopup.isSink ? Font.Bold : Font.Medium
                            }
                        }

                        MouseArea {
                            anchors.fill: parent
                            cursorShape: Qt.PointingHandCursor
                            onClicked: {
                                tray.audioMenuMode = "source";
                                tray.refreshAudioDevices();
                            }
                        }
                    }
                }
            }

            // Level Control Card
            Rectangle {
                Layout.fillWidth: true
                Layout.preferredHeight: 74
                radius: 14
                color: Services.ShellConfig.bgCard
                border.width: 1
                border.color: Services.ShellConfig.borderSubtle

                ColumnLayout {
                    anchors.fill: parent
                    anchors.margins: 10
                    spacing: 8

                    RowLayout {
                        Layout.fillWidth: true
                        spacing: 8

                        Rectangle {
                            width: 24
                            height: 24
                            Layout.preferredWidth: 24
                            Layout.preferredHeight: 24
                            radius: 12
                            clip: true
                            color: audioPopup.sliderMuted
                                ? Services.ShellConfig.accentWithAlpha(0.22)
                                : Services.ShellConfig.bgHover

                            Text {
                                anchors.centerIn: parent
                                text: audioPopup.isSink ? tray.volumeIcon() : tray.micIcon()
                                color: audioPopup.sliderMuted ? tray.accentColor : tray.textColor
                                font.family: tray.iconFontFamily
                                font.pixelSize: 13
                            }

                            MouseArea {
                                anchors.fill: parent
                                cursorShape: Qt.PointingHandCursor
                                onClicked: {
                                    if (audioPopup.isSink)
                                        tray.toggleMute();
                                    else
                                        tray.toggleMicMute();
                                }
                            }
                        }

                        Text {
                            Layout.fillWidth: true
                            text: audioPopup.isSink ? "Volumen general" : "Ganancia de entrada"
                            color: tray.textColor
                            font.family: tray.fontFamily
                            font.pixelSize: 11
                            font.weight: Font.DemiBold
                        }

                        Rectangle {
                            height: 20
                            width: muteTag.implicitWidth + 12
                            Layout.preferredWidth: muteTag.implicitWidth + 12
                            Layout.preferredHeight: 20
                            radius: 10
                            clip: true
                            color: audioPopup.sliderMuted
                                ? tray.accentColor
                                : Services.ShellConfig.bgHover

                            Text {
                                id: muteTag
                                anchors.centerIn: parent
                                text: audioPopup.sliderMuted ? "Muteado" : (audioPopup.sliderValue + "%")
                                color: audioPopup.sliderMuted ? Services.ShellConfig.textOnAccent : tray.textColor
                                font.family: tray.fontFamily
                                font.pixelSize: 10
                                font.weight: Font.Bold
                                font.features: ({ "tnum": 1 })
                            }

                            MouseArea {
                                anchors.fill: parent
                                cursorShape: Qt.PointingHandCursor
                                onClicked: {
                                    if (audioPopup.isSink)
                                        tray.toggleMute();
                                    else
                                        tray.toggleMicMute();
                                }
                            }
                        }
                    }

                    Item {
                        id: audioSliderTrack
                        Layout.fillWidth: true
                        height: 20

                        readonly property real frac: audioPopup.sliderMax > 0
                            ? Math.max(0.0, Math.min(1.0, audioPopup.sliderValue / audioPopup.sliderMax))
                            : 0.0

                        Rectangle {
                            anchors.verticalCenter: parent.verticalCenter
                            width: parent.width
                            height: 7
                            radius: 3.5
                            color: Services.ShellConfig.bgHover

                            Rectangle {
                                width: parent.width * audioSliderTrack.frac
                                height: parent.height
                                radius: 3.5
                                color: audioPopup.sliderMuted ? tray.mutedColor : tray.accentColor
                            }
                        }

                        Rectangle {
                            visible: audioPopup.sliderMax > 100
                            anchors.verticalCenter: parent.verticalCenter
                            x: parent.width * (100.0 / audioPopup.sliderMax) - 1
                            width: 2
                            height: 10
                            radius: 1
                            color: Services.ShellConfig.borderSubtle
                        }

                        Rectangle {
                            width: 15
                            height: 15
                            radius: 7.5
                            anchors.verticalCenter: parent.verticalCenter
                            x: Math.max(0, Math.min(parent.width - width,
                                parent.width * audioSliderTrack.frac - width / 2))
                            color: audioPopup.sliderMuted ? tray.mutedColor : tray.accentColor
                            border.width: 2
                            border.color: Services.ShellConfig.bgPrimary
                        }

                        MouseArea {
                            anchors.fill: parent
                            cursorShape: Qt.PointingHandCursor
                            function applyPos(mx) {
                                const f = Math.max(0.0, Math.min(1.0, mx / width));
                                const pct = Math.round(f * audioPopup.sliderMax);
                                if (audioPopup.isSink)
                                    tray.setVolumePercent(pct);
                                else
                                    tray.setMicVolumePercent(pct);
                            }
                            onPressed: mouse => applyPos(mouse.x)
                            onPositionChanged: mouse => {
                                if (pressed)
                                    applyPos(mouse.x);
                            }
                        }
                    }
                }
            }

            Row {
                visible: audioPopup.isSink
                Layout.alignment: Qt.AlignHCenter
                Layout.preferredWidth: 206
                Layout.preferredHeight: 24
                spacing: 6

                Repeater {
                    model: [
                        { key: "apps", label: "Aplicaciones" },
                        { key: "devices", label: "Dispositivos" }
                    ]

                    delegate: Rectangle {
                        required property var modelData
                        width: 100
                        height: 24
                        radius: 10
                        color: tray.audioSinkPanelView === modelData.key
                            ? Services.ShellConfig.bgHover : "transparent"
                        border.width: tray.audioSinkPanelView === modelData.key ? 1 : 0
                        border.color: Services.ShellConfig.borderSubtle

                        Text {
                            anchors.centerIn: parent
                            text: modelData.label
                            color: tray.audioSinkPanelView === modelData.key
                                ? tray.accentColor : tray.mutedColor
                            font.family: tray.fontFamily
                            font.pixelSize: 10
                            font.weight: tray.audioSinkPanelView === modelData.key
                                ? Font.DemiBold : Font.Medium
                        }

                        MouseArea {
                            anchors.fill: parent
                            cursorShape: Qt.PointingHandCursor
                            onClicked: {
                                tray.audioSinkPanelView = modelData.key;
                                if (modelData.key === "apps")
                                    tray.refreshAppVolumes();
                                else
                                    tray.refreshAudioDevices();
                            }
                        }
                    }
                }
            }

            Text {
                visible: !audioPopup.isSink || tray.audioSinkPanelView === "devices"
                text: audioPopup.isSink ? "Dispositivos de salida" : "Dispositivos de entrada"
                color: tray.mutedColor
                font.family: tray.fontFamily
                font.pixelSize: 10
                font.weight: Font.DemiBold
            }

            Item {
                id: appAudioContainer
                visible: audioPopup.isSink && tray.audioSinkPanelView === "apps"
                Layout.fillWidth: true
                Layout.fillHeight: true

                ListView {
                    id: appVolumeList
                    anchors.fill: parent
                    clip: true
                    spacing: 5
                    boundsBehavior: Flickable.StopAtBounds
                    model: tray.audioStreams

                    delegate: Rectangle {
                        id: appVolumeRow
                        required property var modelData
                        property int pendingPercent: Number(modelData.percent) || 0
                        width: appVolumeList.width
                        height: 62
                        radius: 11
                        color: appVolumeHover.hovered
                            ? Services.ShellConfig.accentWithAlpha(0.1)
                            : Services.ShellConfig.bgCard
                        border.width: 1
                        border.color: Services.ShellConfig.borderSubtle
                        clip: true

                        onModelDataChanged: pendingPercent = Number(modelData.percent) || 0

                        ColumnLayout {
                            anchors.fill: parent
                            anchors.margins: 7
                            spacing: 3

                            RowLayout {
                                Layout.fillWidth: true
                                Layout.preferredHeight: 24
                                spacing: 6

                                Item {
                                    Layout.preferredWidth: 22
                                    Layout.preferredHeight: 22

                                    Image {
                                        id: appVolumeIcon
                                        anchors.fill: parent
                                        source: appVolumeRow.modelData.iconName.length > 0
                                            ? Quickshell.iconPath(appVolumeRow.modelData.iconName) : ""
                                        sourceSize: Qt.size(44, 44)
                                        fillMode: Image.PreserveAspectFit
                                        smooth: true
                                        mipmap: true
                                        asynchronous: true
                                    }

                                    Text {
                                        anchors.centerIn: parent
                                        visible: appVolumeIcon.status !== Image.Ready
                                        text: String(appVolumeRow.modelData.name || "A").charAt(0).toUpperCase()
                                        color: tray.accentColor
                                        font.family: tray.fontFamily
                                        font.pixelSize: 11
                                        font.weight: Font.Bold
                                    }
                                }

                                ColumnLayout {
                                    Layout.fillWidth: true
                                    spacing: 0

                                    Text {
                                        Layout.fillWidth: true
                                        text: appVolumeRow.modelData.name
                                        color: tray.textColor
                                        font.family: tray.fontFamily
                                        font.pixelSize: 10
                                        font.weight: Font.DemiBold
                                        elide: Text.ElideRight
                                    }

                                    Text {
                                        Layout.fillWidth: true
                                        visible: appVolumeRow.modelData.mediaName.length > 0
                                        text: appVolumeRow.modelData.mediaName
                                        color: tray.mutedColor
                                        font.family: tray.fontFamily
                                        font.pixelSize: 8
                                        elide: Text.ElideRight
                                    }
                                }

                                Text {
                                    text: appVolumeRow.pendingPercent + "%"
                                    color: tray.textColor
                                    font.family: tray.fontFamily
                                    font.pixelSize: 9
                                    font.features: ({ "tnum": 1 })
                                }

                                Rectangle {
                                    Layout.preferredWidth: 22
                                    Layout.preferredHeight: 22
                                    radius: 11
                                    clip: true
                                    color: appVolumeRow.modelData.muted
                                        ? Services.ShellConfig.accentWithAlpha(0.2)
                                        : Services.ShellConfig.bgHover

                                    Text {
                                        anchors.centerIn: parent
                                        text: appVolumeRow.modelData.muted
                                            ? String.fromCodePoint(0xf026)
                                            : String.fromCodePoint(0xf028)
                                        color: appVolumeRow.modelData.muted
                                            ? tray.accentColor : tray.textColor
                                        font.family: tray.iconFontFamily
                                        font.pixelSize: 10
                                    }

                                    MouseArea {
                                        anchors.fill: parent
                                        cursorShape: Qt.PointingHandCursor
                                        onClicked: appMuteProc.exec([
                                            "pactl", "set-sink-input-mute",
                                            String(appVolumeRow.modelData.id),
                                            appVolumeRow.modelData.muted ? "0" : "1"
                                        ])
                                    }
                                }
                            }

                            Item {
                                id: appVolumeTrack
                                Layout.fillWidth: true
                                Layout.fillHeight: true

                                readonly property real fraction: audioPopup.sliderMax > 0
                                    ? Math.max(0, Math.min(1,
                                        appVolumeRow.pendingPercent / audioPopup.sliderMax)) : 0

                                Rectangle {
                                    anchors.verticalCenter: parent.verticalCenter
                                    width: parent.width
                                    height: 5
                                    radius: 3
                                    color: Services.ShellConfig.bgHover

                                    Rectangle {
                                        width: parent.width * appVolumeTrack.fraction
                                        height: parent.height
                                        radius: 3
                                        color: appVolumeRow.modelData.muted
                                            ? tray.mutedColor : tray.accentColor
                                    }
                                }

                                Rectangle {
                                    width: 11
                                    height: 11
                                    radius: 6
                                    anchors.verticalCenter: parent.verticalCenter
                                    x: Math.max(0, Math.min(parent.width - width,
                                        parent.width * appVolumeTrack.fraction - width / 2))
                                    color: appVolumeRow.modelData.muted
                                        ? tray.mutedColor : tray.accentColor
                                    border.width: 2
                                    border.color: Services.ShellConfig.bgPrimary
                                }

                                MouseArea {
                                    anchors.fill: parent
                                    cursorShape: Qt.PointingHandCursor

                                    function setFromX(mouseX) {
                                        const max = audioPopup.sliderMax;
                                        appVolumeRow.pendingPercent = Math.round(
                                            Math.max(0, Math.min(1, mouseX / width)) * max);
                                        appVolumeDebounce.restart();
                                    }

                                    onPressed: mouse => {
                                        tray.appVolumeDragging = true;
                                        setFromX(mouse.x);
                                    }
                                    onPositionChanged: mouse => {
                                        if (pressed)
                                            setFromX(mouse.x);
                                    }
                                    onReleased: {
                                        tray.appVolumeDragging = false;
                                    }
                                    onCanceled: tray.appVolumeDragging = false
                                }
                            }
                        }

                        HoverHandler {
                            id: appVolumeHover
                        }

                        Timer {
                            id: appVolumeDebounce
                            interval: 90
                            repeat: false
                            onTriggered: {
                                if (appVolumeProc.running) {
                                    restart();
                                    return;
                                }
                                appVolumeProc.exec([
                                    "pactl", "set-sink-input-volume",
                                    String(appVolumeRow.modelData.id),
                                    appVolumeRow.pendingPercent + "%"
                                ]);
                            }
                        }

                        Process {
                            id: appVolumeProc
                            onExited: (code, status) => {
                                if (code !== 0) {
                                    console.warn("SystemTray: could not set volume for",
                                        appVolumeRow.modelData.name);
                                } else if (appVolumeDebounce.running) {
                                    appVolumeDebounce.restart();
                                } else if (!tray.appVolumeDragging) {
                                    tray.refreshAppVolumes();
                                }
                            }
                        }

                        Process {
                            id: appMuteProc
                            onExited: (code, status) => {
                                if (code !== 0)
                                    console.warn("SystemTray: could not mute",
                                        appVolumeRow.modelData.name);
                                tray.refreshAppVolumes();
                            }
                        }
                    }
                }

                Text {
                    anchors.centerIn: parent
                    visible: tray.audioStreams.length === 0
                    text: "No hay aplicaciones reproduciendo audio"
                    color: tray.mutedColor
                    font.family: tray.fontFamily
                    font.pixelSize: 10
                }
            }

            ListView {
                id: audioDeviceList
                visible: !audioPopup.isSink || tray.audioSinkPanelView === "devices"
                Layout.fillWidth: true
                Layout.fillHeight: true
                clip: true
                spacing: 5
                model: audioPopup.deviceModel

                delegate: Rectangle {
                    id: audioDeviceRow
                    required property var modelData
                    width: audioDeviceList.width
                    height: 36
                    radius: 10
                    color: audioRowHover.containsMouse
                        ? Services.ShellConfig.accentWithAlpha(0.11)
                        : (modelData.active ? Services.ShellConfig.bgCard : "transparent")
                    border.width: modelData.active ? 1 : 0
                    border.color: Services.ShellConfig.accentWithAlpha(0.32)

                    RowLayout {
                        anchors.fill: parent
                        anchors.leftMargin: 10
                        anchors.rightMargin: 10
                        spacing: 8

                        Rectangle {
                            width: 6
                            height: 6
                            radius: 3
                            color: audioDeviceRow.modelData.active ? tray.accentColor : tray.mutedColor
                            opacity: audioDeviceRow.modelData.active ? 1.0 : 0.3
                        }

                        Text {
                            Layout.fillWidth: true
                            text: audioDeviceRow.modelData.name
                            color: audioDeviceRow.modelData.active ? tray.accentColor : tray.textColor
                            font.family: tray.fontFamily
                            font.pixelSize: 11
                            font.weight: audioDeviceRow.modelData.active ? Font.DemiBold : Font.Normal
                            elide: Text.ElideRight
                        }

                        Rectangle {
                            visible: audioDeviceRow.modelData.active
                            height: 18
                            width: activeDevLbl.implicitWidth + 10
                            radius: 9
                            color: Services.ShellConfig.accentWithAlpha(0.16)

                            Text {
                                id: activeDevLbl
                                anchors.centerIn: parent
                                text: "Activo"
                                color: tray.accentColor
                                font.family: tray.fontFamily
                                font.pixelSize: 9
                                font.weight: Font.Bold
                            }
                        }
                    }

                    MouseArea {
                        id: audioRowHover
                        anchors.fill: parent
                        hoverEnabled: true
                        cursorShape: Qt.PointingHandCursor
                        onClicked: tray.setDefaultAudioDevice(audioDeviceRow.modelData.id)
                    }
                }
            }
        }
    }
}
