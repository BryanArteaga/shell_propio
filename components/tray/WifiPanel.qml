import QtQuick
import QtQuick.Layouts
import Quickshell.Networking
import "../" as Components
import "../../services" as Services

Item {
    id: panelRoot

    required property var tray
    required property Item anchorItem

    Components.NotchPopover {
        id: wifiPopup
        open: tray.wifiMenuOpen
        parentWindow: tray.parentWindow
        anchorItem: panelRoot.anchorItem
        isBottom: tray.shellConfig && tray.shellConfig.getSetting("barPosition") === "bottom"
        grabFocus: true
        panelWidth: 332
        panelHeight: tray.pendingWifiSsid.length > 0 ? 416 : 368
        onCloseRequested: tray.wifiMenuOpen = false

        ColumnLayout {
            anchors.fill: parent
            spacing: 10

            RowLayout {
                Layout.fillWidth: true
                spacing: 8

                Rectangle {
                    width: 28
                    height: 28
                    radius: 14
                    color: tray.wifiConnected
                        ? Services.ShellConfig.accentWithAlpha(0.16)
                        : Services.ShellConfig.bgCard

                    Text {
                        anchors.centerIn: parent
                        text: String.fromCodePoint(0xf05a9)
                        color: tray.wifiConnected ? tray.accentColor : tray.mutedColor
                        font.family: tray.iconFontFamily
                        font.pixelSize: 15
                    }
                }

                ColumnLayout {
                    Layout.fillWidth: true
                    spacing: 1

                    Text {
                        text: "Wi-Fi"
                        color: tray.textColor
                        font.family: tray.fontFamily
                        font.pixelSize: 13
                        font.weight: Font.Bold
                    }

                    Text {
                        text: !Networking.wifiEnabled
                            ? "Radio apagada"
                            : (tray.wifiConnected ? "Conectado · " + tray.wifiLabel : "Desconectado")
                        color: tray.wifiConnected ? tray.accentColor : tray.mutedColor
                        font.family: tray.fontFamily
                        font.pixelSize: 10
                        elide: Text.ElideRight
                        Layout.fillWidth: true
                    }
                }

                Rectangle {
                    width: 28
                    height: 28
                    radius: 14
                    color: wifiScanHover.containsMouse
                        ? Services.ShellConfig.accentWithAlpha(0.14)
                        : Services.ShellConfig.bgCard

                    Text {
                        anchors.centerIn: parent
                        text: String.fromCodePoint(0xf0450)
                        color: tray.textColor
                        font.family: tray.iconFontFamily
                        font.pixelSize: 14
                    }

                    MouseArea {
                        id: wifiScanHover
                        anchors.fill: parent
                        hoverEnabled: true
                        cursorShape: Qt.PointingHandCursor
                        onClicked: tray.scanWifi()
                    }
                }

                Rectangle {
                    width: 40
                    height: 22
                    radius: 11
                    color: Networking.wifiEnabled ? tray.accentColor : Services.ShellConfig.bgHover

                    Behavior on color { ColorAnimation { duration: 140 } }

                    Rectangle {
                        width: 16
                        height: 16
                        radius: 8
                        anchors.verticalCenter: parent.verticalCenter
                        x: Networking.wifiEnabled ? parent.width - width - 3 : 3
                        color: Networking.wifiEnabled ? Services.ShellConfig.textOnAccent : tray.textColor

                        Behavior on x { NumberAnimation { duration: 140; easing.type: Easing.OutCubic } }
                    }

                    MouseArea {
                        anchors.fill: parent
                        cursorShape: Qt.PointingHandCursor
                        onClicked: tray.toggleWifiRadio()
                    }
                }
            }

            Rectangle {
                Layout.fillWidth: true
                Layout.preferredHeight: 42
                radius: 12
                visible: tray.wifiConnected && Networking.wifiEnabled
                color: Services.ShellConfig.accentWithAlpha(0.10)
                border.width: 1
                border.color: Services.ShellConfig.accentWithAlpha(0.28)

                RowLayout {
                    anchors.fill: parent
                    anchors.leftMargin: 10
                    anchors.rightMargin: 10
                    spacing: 8

                    Text {
                        text: String.fromCodePoint(0xf0928)
                        color: tray.accentColor
                        font.family: tray.iconFontFamily
                        font.pixelSize: 15
                    }

                    ColumnLayout {
                        Layout.fillWidth: true
                        spacing: 1

                        Text {
                            Layout.fillWidth: true
                            text: tray.wifiLabel
                            color: tray.textColor
                            font.family: tray.fontFamily
                            font.pixelSize: 11
                            font.weight: Font.DemiBold
                            elide: Text.ElideRight
                        }

                        Text {
                            text: "Red activa"
                            color: tray.accentColor
                            font.family: tray.fontFamily
                            font.pixelSize: 9
                        }
                    }

                    Rectangle {
                        height: 22
                        width: disconnLbl.implicitWidth + 14
                        radius: 11
                        color: disconnMouse.containsMouse
                            ? Services.ShellConfig.accentWithAlpha(0.20)
                            : Services.ShellConfig.bgCard

                        Text {
                            id: disconnLbl
                            anchors.centerIn: parent
                            text: "Desconectar"
                            color: tray.textColor
                            font.family: tray.fontFamily
                            font.pixelSize: 10
                            font.weight: Font.Medium
                        }

                        MouseArea {
                            id: disconnMouse
                            anchors.fill: parent
                            hoverEnabled: true
                            cursorShape: Qt.PointingHandCursor
                            onClicked: tray.disconnectWifi()
                        }
                    }
                }
            }

            ListView {
                id: wifiNetworkList
                Layout.fillWidth: true
                Layout.fillHeight: true
                clip: true
                spacing: 5
                model: tray.wifiNetworks

                delegate: Rectangle {
                    id: wifiNetworkRow
                    required property var modelData
                    width: wifiNetworkList.width
                    height: 40
                    radius: 11
                    color: wifiRowHover.containsMouse
                        ? Services.ShellConfig.accentWithAlpha(0.11)
                        : (modelData.active ? Services.ShellConfig.bgCard : "transparent")
                    border.width: modelData.active ? 1 : 0
                    border.color: Services.ShellConfig.accentWithAlpha(0.30)

                    RowLayout {
                        anchors.fill: parent
                        anchors.leftMargin: 10
                        anchors.rightMargin: 10
                        spacing: 8

                        Text {
                            text: {
                                const sig = Number(wifiNetworkRow.modelData.signal) || 0;
                                if (sig >= 75) return String.fromCodePoint(0xf0928);
                                if (sig >= 50) return String.fromCodePoint(0xf0925);
                                if (sig >= 25) return String.fromCodePoint(0xf0922);
                                return String.fromCodePoint(0xf091f);
                            }
                            color: wifiNetworkRow.modelData.active ? tray.accentColor : tray.mutedColor
                            font.family: tray.iconFontFamily
                            font.pixelSize: 14
                        }

                        ColumnLayout {
                            Layout.fillWidth: true
                            spacing: 1

                            Text {
                                Layout.fillWidth: true
                                text: wifiNetworkRow.modelData.ssid
                                color: wifiNetworkRow.modelData.active ? tray.accentColor : tray.textColor
                                font.family: tray.fontFamily
                                font.pixelSize: 11
                                font.weight: wifiNetworkRow.modelData.active ? Font.DemiBold : Font.Medium
                                elide: Text.ElideRight
                            }

                            Text {
                                Layout.fillWidth: true
                                text: wifiNetworkRow.modelData.signal + "%"
                                    + (wifiNetworkRow.modelData.security.length > 0
                                        ? " · " + wifiNetworkRow.modelData.security : " · Abierta")
                                    + (wifiNetworkRow.modelData.saved ? " · Guardada" : "")
                                color: tray.mutedColor
                                font.family: tray.fontFamily
                                font.pixelSize: 9
                                elide: Text.ElideRight
                            }
                        }

                        Text {
                            visible: wifiNetworkRow.modelData.security.length > 0
                            text: String.fromCodePoint(0xf033e)
                            color: tray.mutedColor
                            font.family: tray.iconFontFamily
                            font.pixelSize: 11
                        }

                        Rectangle {
                            height: 22
                            width: wifiActionLbl.implicitWidth + 12
                            radius: 11
                            visible: wifiRowHover.containsMouse || wifiNetworkRow.modelData.active
                            color: wifiNetworkRow.modelData.active
                                ? Services.ShellConfig.bgHover
                                : Services.ShellConfig.accentWithAlpha(0.18)

                            Text {
                                id: wifiActionLbl
                                anchors.centerIn: parent
                                text: wifiNetworkRow.modelData.active ? "Activa" : "Conectar"
                                color: wifiNetworkRow.modelData.active ? tray.mutedColor : tray.accentColor
                                font.family: tray.fontFamily
                                font.pixelSize: 9
                                font.weight: Font.DemiBold
                            }
                        }
                    }

                    MouseArea {
                        id: wifiRowHover
                        anchors.fill: parent
                        hoverEnabled: true
                        cursorShape: Qt.PointingHandCursor
                        onClicked: {
                            if (wifiNetworkRow.modelData.active)
                                tray.disconnectWifi();
                            else
                                tray.requestWifiConnection(wifiNetworkRow.modelData);
                        }
                    }
                }
            }

            Rectangle {
                Layout.fillWidth: true
                Layout.preferredHeight: 62
                radius: 12
                visible: tray.pendingWifiSsid.length > 0
                color: Services.ShellConfig.bgCard
                border.width: 1
                border.color: Services.ShellConfig.borderSubtle

                ColumnLayout {
                    anchors.fill: parent
                    anchors.margins: 8
                    spacing: 5

                    Text {
                        text: "Contraseña · " + tray.pendingWifiSsid
                        color: tray.mutedColor
                        font.family: tray.fontFamily
                        font.pixelSize: 9
                        elide: Text.ElideRight
                    }

                    RowLayout {
                        Layout.fillWidth: true
                        spacing: 6

                        TextInput {
                            Layout.fillWidth: true
                            Layout.preferredHeight: 26
                            leftPadding: 8
                            verticalAlignment: TextInput.AlignVCenter
                            echoMode: TextInput.Password
                            text: tray.wifiPassword
                            onTextChanged: tray.wifiPassword = text
                            onAccepted: tray.connectWifi(tray.pendingWifiSsid)
                            color: tray.textColor
                            font.family: tray.fontFamily
                            font.pixelSize: 10
                            Rectangle {
                                anchors.fill: parent
                                z: -1
                                radius: 8
                                color: Services.ShellConfig.bgPrimary
                                border.width: 1
                                border.color: Services.ShellConfig.borderSubtle
                            }
                        }

                        Rectangle {
                            height: 26
                            width: connBtnTxt.implicitWidth + 14
                            radius: 8
                            color: tray.accentColor

                            Text {
                                id: connBtnTxt
                                anchors.centerIn: parent
                                text: "Unirse"
                                color: Services.ShellConfig.textOnAccent
                                font.family: tray.fontFamily
                                font.pixelSize: 10
                                font.weight: Font.DemiBold
                            }

                            MouseArea {
                                anchors.fill: parent
                                cursorShape: Qt.PointingHandCursor
                                onClicked: tray.connectWifi(tray.pendingWifiSsid)
                            }
                        }

                        Rectangle {
                            height: 26
                            width: 26
                            radius: 8
                            color: Services.ShellConfig.bgHover

                            Text {
                                anchors.centerIn: parent
                                text: "×"
                                color: tray.mutedColor
                                font.family: tray.fontFamily
                                font.pixelSize: 13
                            }

                            MouseArea {
                                anchors.fill: parent
                                cursorShape: Qt.PointingHandCursor
                                onClicked: {
                                    tray.pendingWifiSsid = "";
                                    tray.wifiPassword = "";
                                }
                            }
                        }
                    }
                }
            }
        }
    }
}
