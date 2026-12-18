import QtQuick
import QtQuick.Layouts
import Quickshell
import Quickshell.Wayland
import "../../services" as Services

PanelWindow {
    id: root

    required property bool active
    required property string message
    required property int icon

    anchors {
        top: true
        bottom: true
        left: true
        right: true
    }
    color: "transparent"
    exclusionMode: ExclusionMode.Ignore
    visible: root.active

    WlrLayershell.namespace: "shell-propio-shutdown-transition"
    WlrLayershell.layer: WlrLayer.Overlay
    WlrLayershell.keyboardFocus: WlrKeyboardFocus.None

    Rectangle {
        anchors.fill: parent
        color: Services.ShellConfig.bgPrimary
        opacity: root.active ? 1 : 0
        Behavior on opacity {
            NumberAnimation {
                duration: Services.ShellConfig.animationDuration(420)
                easing.type: Easing.OutCubic
            }
        }

        ColumnLayout {
            anchors.centerIn: parent
            spacing: 14
            opacity: root.active ? 1 : 0
            scale: root.active ? 1 : 0.94

            Behavior on opacity {
                NumberAnimation {
                    duration: Services.ShellConfig.animationDuration(320)
                    easing.type: Easing.OutCubic
                }
            }
            Behavior on scale {
                NumberAnimation {
                    duration: Services.ShellConfig.animationDuration(420)
                    easing.type: Easing.OutCubic
                }
            }

            Text {
                Layout.alignment: Qt.AlignHCenter
                text: String.fromCodePoint(root.icon)
                color: Services.ShellConfig.accentColor
                font.family: "Symbols Nerd Font"
                font.pixelSize: 34
            }

            Text {
                Layout.alignment: Qt.AlignHCenter
                text: root.message
                color: Services.ShellConfig.textPrimary
                font.family: "Red Hat Text"
                font.pixelSize: 15
                font.weight: Font.Medium
            }
        }
    }
}
