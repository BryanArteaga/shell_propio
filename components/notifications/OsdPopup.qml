import QtQuick
import QtQuick.Effects
import QtQuick.Layouts
import Quickshell
import Quickshell.Wayland
import "../../services" as Services

PanelWindow {
    id: root

    required property var service
    property string fontFamily: "Red Hat Text"
    property string iconFontFamily: "Symbols Nerd Font"
    property color surfaceColor: Services.ShellConfig.bgPrimary
    property color accentColor: Services.ShellConfig.accentColor
    property color trackColor: Services.ShellConfig.bgHover
    property color textColor: Services.ShellConfig.textPrimary
    property color mutedColor: Services.ShellConfig.textSecondary

    readonly property bool isShowing: service !== null && service.active
    readonly property bool statusMode: service !== null && service.kind !== "progress"
    readonly property string position: root.statusMode
        ? "bottom-center" : String(Services.ShellConfig.getSetting("osdPosition"))

    anchors {
        top: true
        bottom: true
        left: true
        right: true
    }

    color: "transparent"
    exclusionMode: ExclusionMode.Ignore
    visible: isShowing || osdPill.opacity > 0.01

    WlrLayershell.namespace: "shell-propio-osd"
    WlrLayershell.layer: WlrLayer.Overlay
    WlrLayershell.keyboardFocus: WlrKeyboardFocus.None

    // Entire OSD window is click-through
    mask: Region {}

    Item {
        id: osdPill
        width: root.statusMode ? 300 : 240
        height: 46
        anchors {
            horizontalCenter: root.position === "right-center"
                ? undefined : parent.horizontalCenter
            verticalCenter: root.position === "right-center"
                ? parent.verticalCenter : undefined
            top: root.position === "top-center"
                ? parent.top : undefined
            bottom: root.position === "bottom-center"
                ? parent.bottom : undefined
            right: root.position === "right-center"
                ? parent.right : undefined
            topMargin: 36
            bottomMargin: 36
            rightMargin: 36
        }

        scale: root.isShowing ? 1.0 : 0.92
        opacity: root.isShowing ? 1.0 : 0.0

        Behavior on width {
            NumberAnimation {
                duration: Services.ShellConfig.animationDuration(180)
                easing.type: Easing.OutCubic
            }
        }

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
            border.color: Services.ShellConfig.accentWithAlpha(0.1176)
        }

        RowLayout {
            anchors {
                fill: parent
                leftMargin: 16
                rightMargin: 16
            }
            spacing: 12

            // Dynamic status icon
            Text {
                Layout.preferredWidth: 20
                horizontalAlignment: Text.AlignHCenter
                text: root.service ? root.service.icon : ""
                color: root.statusMode
                    ? (root.service.statusEnabled ? root.accentColor : root.mutedColor)
                    : ((root.service && root.service.isMuted) ? root.mutedColor : root.textColor)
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
                visible: !root.statusMode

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
                Layout.fillWidth: true
                visible: root.statusMode
                text: root.service ? root.service.label : ""
                color: root.textColor
                font.family: root.fontFamily
                font.pixelSize: 12
                font.weight: Font.DemiBold
                elide: Text.ElideRight
            }

            Text {
                Layout.preferredWidth: 38
                visible: !root.statusMode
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
