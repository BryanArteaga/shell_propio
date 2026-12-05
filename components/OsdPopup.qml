import QtQuick
import QtQuick.Effects
import QtQuick.Layouts
import Quickshell
import Quickshell.Wayland

PanelWindow {
    id: root

    required property var service
    property string fontFamily: "Red Hat Text"
    property string iconFontFamily: "Symbols Nerd Font"
    property color surfaceColor: "#000000"
    property color accentColor: "#cba6f7"
    property color trackColor: "#1e1e2e"
    property color textColor: "#cdd6f4"
    property color mutedColor: "#6c7086"

    readonly property bool isShowing: service !== null && service.active

    anchors {
        bottom: true
    }

    margins {
        bottom: 36
    }

    color: "transparent"
    exclusionMode: ExclusionMode.Ignore
    visible: isShowing || osdPill.opacity > 0.01

    WlrLayershell.namespace: "shell-propio-osd"
    WlrLayershell.layer: WlrLayer.Overlay
    WlrLayershell.keyboardFocus: WlrKeyboardFocus.None

    // Entire OSD window is click-through
    mask: Region {}

    implicitWidth: 264
    implicitHeight: 70

    Item {
        id: osdPill
        width: 240
        height: 46
        anchors.centerIn: parent

        scale: root.isShowing ? 1.0 : 0.92
        opacity: root.isShowing ? 1.0 : 0.0

        Behavior on scale {
            NumberAnimation {
                duration: 180
                easing.type: Easing.OutCubic
            }
        }

        Behavior on opacity {
            NumberAnimation {
                duration: 180
                easing.type: Easing.OutCubic
            }
        }

        Rectangle {
            id: pillBg
            anchors.fill: parent
            radius: 23
            color: root.surfaceColor
            visible: false
            layer.enabled: true
        }

        MultiEffect {
            anchors.fill: pillBg
            source: pillBg
            autoPaddingEnabled: true
            shadowEnabled: true
            shadowColor: "#99000000"
            shadowBlur: 0.5
            shadowVerticalOffset: 4
            shadowHorizontalOffset: 0
        }

        Rectangle {
            anchors.fill: parent
            radius: 23
            color: "transparent"
            border.width: 1
            border.color: "#1effffff"
        }

        RowLayout {
            anchors {
                fill: parent
                leftMargin: 16
                rightMargin: 16
            }
            spacing: 12

            // Dynamic volume / brightness icon
            Text {
                Layout.preferredWidth: 20
                horizontalAlignment: Text.AlignHCenter
                text: root.service ? root.service.icon : ""
                color: (root.service && root.service.isMuted) ? root.mutedColor : root.textColor
                font.family: root.iconFontFamily
                font.pixelSize: 16

                Behavior on color {
                    ColorAnimation { duration: 120 }
                }
            }

            // Progress bar
            Rectangle {
                id: progressTrack
                Layout.fillWidth: true
                height: 6
                radius: 3
                color: root.trackColor
                clip: true

                readonly property real fillFraction: root.service
                    ? Math.max(0.0, Math.min(1.0, root.service.value / 100.0))
                    : 0.0

                Rectangle {
                    anchors {
                        left: parent.left
                        top: parent.top
                        bottom: parent.bottom
                    }
                    radius: 3
                    width: parent.width * progressTrack.fillFraction
                    color: (root.service && root.service.isMuted) ? root.mutedColor : root.accentColor

                    Behavior on width {
                        NumberAnimation {
                            duration: 120
                            easing.type: Easing.OutCubic
                        }
                    }

                    Behavior on color {
                        ColorAnimation { duration: 120 }
                    }
                }
            }

            // Tabular percentage label
            Text {
                Layout.preferredWidth: 38
                horizontalAlignment: Text.AlignRight
                text: root.service ? (root.service.value + "%") : "0%"
                color: (root.service && root.service.isMuted) ? root.mutedColor : root.textColor
                font.family: root.fontFamily
                font.pixelSize: 12
                font.weight: Font.DemiBold
                font.features: ({ "tnum": 1 })
            }
        }
    }
}
