import QtQuick
import QtQuick.Effects
import QtQuick.Layouts
import Quickshell
import Quickshell.Io
import Quickshell.Wayland
import "../../services" as Services

PanelWindow {
    id: root

    property bool active: false
    property int selectedIndex: 0

    signal closeRequested()
    signal toggleRequested()
    signal lockRequested()
    signal shutdownRequested(string message, int icon, var command)

    readonly property var actions: [
        { label: "Bloquear", icon: 0xf033e },
        { label: "Suspender", icon: 0xf04b2 },
        { label: "Cerrar sesión", icon: 0xf0343 },
        { label: "Reiniciar", icon: 0xf0709 },
        { label: "Apagar", icon: 0xf0425 }
    ]

    function activateAction(index) {
        if (index < 0 || index >= root.actions.length)
            return;

        root.closeRequested();
        if (index === 0) {
            root.lockRequested();
            return;
        }

        const commands = [
            [],
            ["loginctl", "suspend"],
            ["niri", "msg", "action", "quit", "--skip-confirmation"],
            ["loginctl", "reboot"],
            ["loginctl", "poweroff"]
        ];

        if (index >= 2) {
            const messages = [
                "", "", "Cerrando sesión...", "Reiniciando...", "Apagando..."
            ];
            root.shutdownRequested(messages[index], root.actions[index].icon, commands[index]);
            return;
        }

        Quickshell.execDetached(commands[index]);
    }

    anchors {
        top: true
        bottom: true
        left: true
        right: true
    }
    color: "transparent"
    exclusionMode: ExclusionMode.Ignore
    visible: root.active

    WlrLayershell.namespace: "shell-propio-power-menu"
    WlrLayershell.layer: WlrLayer.Overlay
    WlrLayershell.keyboardFocus: root.active
        ? WlrKeyboardFocus.Exclusive : WlrKeyboardFocus.None

    onActiveChanged: {
        if (root.active) {
            root.selectedIndex = 0;
            menuContent.focus = true;
            Qt.callLater(() => menuContent.forceActiveFocus());
        } else {
            menuContent.focus = false;
        }
    }

    IpcHandler {
        target: "powermenu"
        function toggle(): void {
            root.toggleRequested();
        }
    }

    Rectangle {
        anchors.fill: parent
        color: Qt.rgba(0, 0, 0,
            Number(Services.ShellConfig.getSetting("modalBackdropOpacity")))
        visible: root.active

        MouseArea {
            anchors.fill: parent
            enabled: root.active
            acceptedButtons: Qt.LeftButton
            onClicked: root.closeRequested()
        }
    }

    Rectangle {
        id: card
        width: 240
        height: 324
        radius: Services.ShellConfig.getSetting("radiusMode") === "compact" ? 16 : 24
        color: Services.ShellConfig.bgPrimary
        border.width: 1
        border.color: Services.ShellConfig.borderSubtle
        anchors {
            right: parent.right
            rightMargin: 24
            verticalCenter: parent.verticalCenter
        }
        opacity: root.active ? 1 : 0
        transform: Translate {
            x: root.active ? 0 : 24
            Behavior on x {
                NumberAnimation { duration: 170; easing.type: Easing.OutCubic }
            }
        }
        Behavior on opacity {
            NumberAnimation { duration: 170; easing.type: Easing.OutCubic }
        }

        Rectangle {
            id: shadowSource
            anchors.fill: parent
            radius: parent.radius
            color: Services.ShellConfig.bgPrimary
            visible: false
            layer.enabled: true
        }

        MultiEffect {
            anchors.fill: shadowSource
            source: shadowSource
            autoPaddingEnabled: true
            shadowEnabled: true
            shadowColor: "#cc000000"
            shadowBlur: 0.8
            shadowVerticalOffset: 8
            shadowHorizontalOffset: 0
        }

        Item {
            id: menuContent
            anchors.fill: parent
            anchors.margins: 12
            focus: root.active
            Keys.priority: Keys.BeforeItem
            Keys.onPressed: event => {
                if (event.key === Qt.Key_Escape) {
                    root.closeRequested();
                    event.accepted = true;
                } else if (event.key === Qt.Key_Down) {
                    root.selectedIndex = (root.selectedIndex + 1) % root.actions.length;
                    event.accepted = true;
                } else if (event.key === Qt.Key_Up) {
                    root.selectedIndex = (root.selectedIndex - 1
                        + root.actions.length) % root.actions.length;
                    event.accepted = true;
                } else if (event.key >= Qt.Key_1 && event.key <= Qt.Key_5) {
                    root.activateAction(event.key - Qt.Key_1);
                    event.accepted = true;
                } else if (event.key === Qt.Key_Return || event.key === Qt.Key_Enter) {
                    root.activateAction(root.selectedIndex);
                    event.accepted = true;
                }
            }

            ColumnLayout {
                anchors.fill: parent
                spacing: 8

                Text {
                    Layout.fillWidth: true
                    Layout.preferredHeight: 28
                    text: "Sesión"
                    color: Services.ShellConfig.textPrimary
                    font.family: "Red Hat Text"
                    font.pixelSize: 14
                    font.weight: Font.DemiBold
                    verticalAlignment: Text.AlignVCenter
                    leftPadding: 8
                }

                Repeater {
                    model: root.actions

                    delegate: Rectangle {
                        id: actionRow
                        required property int index
                        required property var modelData
                        Layout.fillWidth: true
                        Layout.preferredHeight: 48
                        radius: 14
                        color: root.selectedIndex === actionRow.index
                            ? Services.ShellConfig.bgHover : "transparent"

                        Rectangle {
                            anchors {
                                left: parent.left
                                top: parent.top
                                bottom: parent.bottom
                            }
                            width: 3
                            radius: 2
                            color: Services.ShellConfig.accentColor
                            visible: root.selectedIndex === actionRow.index
                        }

                        RowLayout {
                            anchors.fill: parent
                            anchors.leftMargin: 12
                            anchors.rightMargin: 8
                            spacing: 9

                            Text {
                                Layout.preferredWidth: 20
                                text: String.fromCodePoint(actionRow.modelData.icon)
                                color: root.selectedIndex === actionRow.index
                                    ? Services.ShellConfig.accentColor : Services.ShellConfig.textPrimary
                                font.family: "Symbols Nerd Font"
                                font.pixelSize: 16
                            }

                            Text {
                                Layout.fillWidth: true
                                text: actionRow.modelData.label
                                color: Services.ShellConfig.textPrimary
                                font.family: "Red Hat Text"
                                font.pixelSize: 12
                                font.weight: Font.Medium
                                elide: Text.ElideRight
                            }

                            Rectangle {
                                Layout.preferredWidth: 26
                                Layout.preferredHeight: 26
                                radius: 8
                                color: Services.ShellConfig.bgHover

                                Text {
                                    anchors.centerIn: parent
                                    text: actionRow.index + 1
                                    color: Services.ShellConfig.accentColor
                                    font.family: "Red Hat Text"
                                    font.pixelSize: 11
                                    font.weight: Font.Bold
                                }
                            }
                        }

                        MouseArea {
                            anchors.fill: parent
                            hoverEnabled: true
                            cursorShape: Qt.PointingHandCursor
                            onEntered: root.selectedIndex = actionRow.index
                            onClicked: root.activateAction(actionRow.index)
                        }
                    }
                }
            }
        }
    }
}
