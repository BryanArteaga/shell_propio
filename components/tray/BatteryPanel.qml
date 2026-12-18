import QtQuick
import QtQuick.Layouts
import "../" as Components
import "../../services" as Services

Item {
    id: panelRoot

    required property var tray
    required property Item anchorItem

    Components.NotchPopover {
        id: batteryPopup
        open: tray.batteryMenuOpen
        parentWindow: tray.parentWindow
        anchorItem: panelRoot.anchorItem
        isBottom: tray.shellConfig && tray.shellConfig.getSetting("barPosition") === "bottom"
        panelWidth: 304
        panelHeight: (tray.powerProfilesAvailable ? 240 : 212)
            + (tray.backlightPresent ? 56 : 0)
            + (tray.batteryCareAvailable ? 48 : 0)
        onCloseRequested: tray.batteryMenuOpen = false

        readonly property color stateColor: {
            if (tray.batteryStatus === "Charging" || tray.batteryStatus === "Full")
                return tray.chargingColor;
            if (tray.batteryPercent <= 20)
                return tray.lowBatteryColor;
            return tray.accentColor;
        }

        ColumnLayout {
            anchors.fill: parent
            spacing: 10

            // Header
            RowLayout {
                Layout.fillWidth: true
                spacing: 8

                Rectangle {
                    width: 30
                    height: 30
                    radius: 15
                    color: Services.ShellConfig.bgCard

                    Text {
                        anchors.centerIn: parent
                        text: tray.batteryIcon(tray.batteryPercent, tray.batteryStatus)
                        color: batteryPopup.stateColor
                        font.family: tray.iconFontFamily
                        font.pixelSize: 15
                    }
                }

                ColumnLayout {
                    Layout.fillWidth: true
                    spacing: 1

                    Text {
                        text: "Batería"
                        color: tray.textColor
                        font.family: tray.fontFamily
                        font.pixelSize: 13
                        font.weight: Font.Bold
                    }

                    Text {
                        text: {
                            const st = tray.batteryStatus === "Charging" ? "Cargando"
                                : (tray.batteryStatus === "Full" ? "Completa"
                                : (tray.batteryStatus === "Discharging" ? "En uso" : tray.batteryStatus));
                            return st + (tray.batteryPowerW > 0.05 ? " · " + tray.batteryPowerW.toFixed(1) + " W" : "");
                        }
                        color: batteryPopup.stateColor
                        font.family: tray.fontFamily
                        font.pixelSize: 10
                        font.weight: Font.Medium
                    }
                }

                Text {
                    text: tray.batteryPercent + "%"
                    color: tray.textColor
                    font.family: tray.fontFamily
                    font.pixelSize: 18
                    font.weight: Font.Bold
                    font.features: ({ "tnum": 1 })
                }
            }

            // Charge Progress Card
            Rectangle {
                Layout.fillWidth: true
                Layout.preferredHeight: 36
                radius: 12
                color: Services.ShellConfig.bgCard
                border.width: 1
                border.color: Services.ShellConfig.borderSubtle

                RowLayout {
                    anchors.fill: parent
                    anchors.leftMargin: 10
                    anchors.rightMargin: 10
                    spacing: 10

                    Rectangle {
                        Layout.fillWidth: true
                        height: 8
                        radius: 4
                        color: Services.ShellConfig.bgHover

                        Rectangle {
                            width: parent.width * Math.max(0.0, Math.min(1.0, tray.batteryPercent / 100.0))
                            height: parent.height
                            radius: 4
                            color: batteryPopup.stateColor

                            Behavior on width { NumberAnimation { duration: 180; easing.type: Easing.OutCubic } }
                        }
                    }

                    Text {
                        text: tray.batteryName
                        color: tray.mutedColor
                        font.family: tray.fontFamily
                        font.pixelSize: 9
                        font.weight: Font.Medium
                    }
                }
            }

            Rectangle {
                Layout.fillWidth: true
                Layout.preferredHeight: 42
                radius: 12
                visible: tray.batteryCareAvailable
                color: Services.ShellConfig.bgCard
                border.width: 1
                border.color: Services.ShellConfig.borderSubtle

                RowLayout {
                    anchors.fill: parent
                    anchors.leftMargin: 10
                    anchors.rightMargin: 10
                    spacing: 8

                    Text {
                        text: "󰂄"
                        color: tray.batteryCareEnabled ? tray.accentColor : tray.mutedColor
                        font.family: tray.iconFontFamily
                        font.pixelSize: 14
                    }

                    ColumnLayout {
                        Layout.fillWidth: true
                        spacing: 1

                        Text {
                            text: "Cuidado de batería"
                            color: tray.textColor
                            font.family: tray.fontFamily
                            font.pixelSize: 10
                            font.weight: Font.DemiBold
                        }

                        Text {
                            text: tray.batteryCareBusy ? "Aplicando..."
                                : (tray.batteryCareEnabled
                                    ? "Carga limitada a ~60%" : "Limita la carga máxima")
                            color: tray.mutedColor
                            font.family: tray.fontFamily
                            font.pixelSize: 9
                        }
                    }

                    Rectangle {
                        Layout.preferredWidth: 34
                        Layout.preferredHeight: 20
                        radius: 10
                        color: tray.batteryCareEnabled
                            ? tray.accentColor : Services.ShellConfig.bgHover
                        opacity: tray.batteryCareBusy ? 0.55 : 1

                        Rectangle {
                            width: 14
                            height: 14
                            radius: 7
                            y: 3
                            x: tray.batteryCareEnabled ? 17 : 3
                            color: tray.batteryCareEnabled
                                ? Services.ShellConfig.textOnAccent : tray.mutedColor
                            Behavior on x {
                                NumberAnimation { duration: 150; easing.type: Easing.OutCubic }
                            }
                        }

                        MouseArea {
                            anchors.fill: parent
                            enabled: !tray.batteryCareBusy
                            cursorShape: Qt.PointingHandCursor
                            onClicked: tray.setBatteryCare(!tray.batteryCareEnabled)
                        }
                    }
                }
            }

            // Power Profile Segmented Selector (if available) or Governor chip
            ColumnLayout {
                Layout.fillWidth: true
                spacing: 6
                visible: tray.powerProfilesAvailable

                Text {
                    text: "Perfil de energía"
                    color: tray.mutedColor
                    font.family: tray.fontFamily
                    font.pixelSize: 10
                    font.weight: Font.DemiBold
                }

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
                        spacing: 3

                        Repeater {
                            model: [
                                { id: "power-saver", label: "Ahorro" },
                                { id: "balanced", label: "Balance" },
                                { id: "performance", label: "Turbo" }
                            ]
                            delegate: Rectangle {
                                required property var modelData
                                readonly property bool active: tray.powerProfile === modelData.id
                                Layout.fillWidth: true
                                Layout.fillHeight: true
                                radius: 13
                                color: active ? tray.accentColor : "transparent"

                                Text {
                                    anchors.centerIn: parent
                                    text: modelData.label
                                    color: active ? Services.ShellConfig.textOnAccent : tray.textColor
                                    font.family: tray.fontFamily
                                    font.pixelSize: 10
                                    font.weight: active ? Font.Bold : Font.Medium
                                }

                                MouseArea {
                                    anchors.fill: parent
                                    cursorShape: Qt.PointingHandCursor
                                    onClicked: tray.setPowerProfile(modelData.id)
                                }
                            }
                        }
                    }
                }
            }

            Rectangle {
                Layout.fillWidth: true
                Layout.preferredHeight: 32
                radius: 11
                visible: !tray.powerProfilesAvailable && tray.cpuGovernor.length > 0
                color: Services.ShellConfig.bgCard
                border.width: 1
                border.color: Services.ShellConfig.borderSubtle

                RowLayout {
                    anchors.fill: parent
                    anchors.leftMargin: 10
                    anchors.rightMargin: 10

                    Text {
                        Layout.fillWidth: true
                        text: "Gobernador CPU"
                        color: tray.mutedColor
                        font.family: tray.fontFamily
                        font.pixelSize: 10
                    }

                    Text {
                        text: tray.cpuGovernor
                        color: tray.accentColor
                        font.family: tray.fontFamily
                        font.pixelSize: 10
                        font.weight: Font.DemiBold
                    }
                }
            }

            // Quick Brightness Slider
            Rectangle {
                Layout.fillWidth: true
                Layout.preferredHeight: 46
                radius: 12
                visible: tray.backlightPresent
                color: Services.ShellConfig.bgCard
                border.width: 1
                border.color: Services.ShellConfig.borderSubtle

                RowLayout {
                    anchors.fill: parent
                    anchors.leftMargin: 10
                    anchors.rightMargin: 10
                    spacing: 8

                    Text {
                        text: String.fromCodePoint(0xf0599)
                        color: tray.accentColor
                        font.family: tray.iconFontFamily
                        font.pixelSize: 14
                    }

                    Item {
                        id: batBrightTrack
                        Layout.fillWidth: true
                        height: 20
                        readonly property real frac: Math.max(0.0, Math.min(1.0, tray.brightnessPercent / 100.0))

                        Rectangle {
                            anchors.verticalCenter: parent.verticalCenter
                            width: parent.width
                            height: 6
                            radius: 3
                            color: Services.ShellConfig.bgHover

                            Rectangle {
                                width: parent.width * batBrightTrack.frac
                                height: parent.height
                                radius: 3
                                color: tray.accentColor
                            }
                        }

                        Rectangle {
                            width: 14
                            height: 14
                            radius: 7
                            anchors.verticalCenter: parent.verticalCenter
                            x: Math.max(0, Math.min(parent.width - width,
                                parent.width * batBrightTrack.frac - width / 2))
                            color: tray.accentColor
                            border.width: 2
                            border.color: Services.ShellConfig.bgPrimary
                        }

                        MouseArea {
                            anchors.fill: parent
                            cursorShape: Qt.PointingHandCursor
                            function applyPos(mx) {
                                const f = Math.max(0.0, Math.min(1.0, mx / width));
                                tray.setBrightnessPercent(Math.round(f * 100));
                            }
                            onPressed: mouse => applyPos(mouse.x)
                            onPositionChanged: mouse => {
                                if (pressed)
                                    applyPos(mouse.x);
                            }
                        }
                    }

                    Text {
                        Layout.preferredWidth: 34
                        horizontalAlignment: Text.AlignRight
                        text: tray.brightnessPercent + "%"
                        color: tray.textColor
                        font.family: tray.fontFamily
                        font.pixelSize: 10
                        font.weight: Font.DemiBold
                        font.features: ({ "tnum": 1 })
                    }
                }
            }

            // Footer: Power Menu
            Rectangle {
                Layout.fillWidth: true
                Layout.preferredHeight: 34
                radius: 12
                color: pwrMenuHover.containsMouse
                    ? Services.ShellConfig.accentWithAlpha(0.16)
                    : Services.ShellConfig.bgCard
                border.width: 1
                border.color: Services.ShellConfig.borderSubtle

                Row {
                    anchors.centerIn: parent
                    spacing: 6

                    Text {
                        anchors.verticalCenter: parent.verticalCenter
                        text: String.fromCodePoint(0xf0425)
                        color: tray.lowBatteryColor
                        font.family: tray.iconFontFamily
                        font.pixelSize: 13
                    }

                    Text {
                        anchors.verticalCenter: parent.verticalCenter
                        text: "Opciones de apagado"
                        color: tray.textColor
                        font.family: tray.fontFamily
                        font.pixelSize: 11
                        font.weight: Font.Medium
                    }
                }

                MouseArea {
                    id: pwrMenuHover
                    anchors.fill: parent
                    hoverEnabled: true
                    cursorShape: Qt.PointingHandCursor
                    onClicked: {
                        tray.closePopovers();
                        tray.powerMenuRequested();
                    }
                }
            }
        }
    }
}
