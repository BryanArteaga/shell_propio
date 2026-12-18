import QtQuick
import QtQuick.Layouts
import "../../services" as Services

Item {
    id: settingControl
    required property var definition
    required property var controller

    visible: settingControl.definition.type !== "sectionHeader"
        && settingControl.definition.type !== "trayCard"
    width: 238
    height: parent.height - 12
    anchors {
        right: parent.right
        verticalCenter: parent.verticalCenter
        rightMargin: 10
    }

    Rectangle {
        id: toggleControl
        visible: settingControl.definition.type === "toggle"
        width: 82
        height: 30
        radius: 15
        anchors.right: parent.right
        anchors.verticalCenter: parent.verticalCenter
        color: controller.settingValue(settingControl.definition)
            ? Services.ShellConfig.accentWithAlpha(0.2) : Services.ShellConfig.bgHover
        border.width: 1
        border.color: controller.settingValue(settingControl.definition)
            ? Services.ShellConfig.accentColor : Services.ShellConfig.borderSubtle

        Text {
            anchors.centerIn: parent
            text: controller.settingValue(settingControl.definition) ? "Activado" : "Desactivado"
            color: controller.settingValue(settingControl.definition)
                ? Services.ShellConfig.accentColor : Services.ShellConfig.textSecondary
            font.family: "Red Hat Text"
            font.pixelSize: 9
        }

        MouseArea {
            anchors.fill: parent
            onClicked: controller.setSetting(settingControl.definition.key,
                !controller.settingValue(settingControl.definition))
        }
    }

    Rectangle {
        id: choiceControl
        visible: settingControl.definition.type === "choice"
        width: 228
        height: 32
        radius: 11
        anchors.right: parent.right
        anchors.verticalCenter: parent.verticalCenter
        color: Services.ShellConfig.bgPrimary
        border.width: 1
        border.color: Services.ShellConfig.borderSubtle

        Text {
            anchors {
                left: parent.left
                right: parent.right
                verticalCenter: parent.verticalCenter
                leftMargin: 12
                rightMargin: 12
            }
            horizontalAlignment: Text.AlignHCenter
            text: controller.displayValue(settingControl.definition)
            color: Services.ShellConfig.accentColor
            font.family: "Red Hat Text"
            font.pixelSize: 10
            elide: Text.ElideRight
        }

        MouseArea {
            anchors.fill: parent
            onClicked: controller.stepChoice(settingControl.definition, 1)
        }
    }

    Item {
        id: rangeControl
        visible: settingControl.definition.type === "range"
            || settingControl.definition.type === "hardwareRange"
        width: 228
        height: 38
        anchors.right: parent.right
        anchors.verticalCenter: parent.verticalCenter

        property real fraction: {
            const def = settingControl.definition;
            const value = Number(controller.settingValue(def));
            return Math.max(0, Math.min(1,
                (value - def.min) / (def.max - def.min)));
        }

        Text {
            anchors.right: parent.right
            anchors.top: parent.top
            text: controller.displayValue(settingControl.definition)
            color: Services.ShellConfig.textPrimary
            font.family: "Red Hat Mono"
            font.pixelSize: 9
        }

        Rectangle {
            id: rangeTrack
            anchors.left: parent.left
            anchors.right: parent.right
            anchors.bottom: parent.bottom
            height: 5
            radius: 3
            color: Services.ShellConfig.bgHover

            Rectangle {
                width: parent.width * rangeControl.fraction
                height: parent.height
                radius: 3
                color: Services.ShellConfig.accentColor
            }

            Rectangle {
                width: 13
                height: 13
                radius: 7
                x: Math.max(0, Math.min(parent.width - width,
                    parent.width * rangeControl.fraction - width / 2))
                anchors.verticalCenter: parent.verticalCenter
                color: Services.ShellConfig.textPrimary
                border.width: 2
                border.color: Services.ShellConfig.accentColor
            }

            MouseArea {
                anchors.fill: parent
                onPressed: mouse => controller.applyRange(
                    settingControl.definition, mouse.x / width)
                onPositionChanged: mouse => {
                    if (pressed)
                        controller.applyRange(settingControl.definition,
                            mouse.x / width);
                }
            }
        }
    }

    Rectangle {
        id: textControl
        visible: settingControl.definition.type === "text"
            || settingControl.definition.type === "color"
        width: 228
        height: 32
        radius: 10
        anchors.right: parent.right
        anchors.verticalCenter: parent.verticalCenter
        color: Services.ShellConfig.bgPrimary
        border.width: 1
        border.color: Services.ShellConfig.borderSubtle

        TextInput {
            id: valueInput
            anchors.fill: parent
            anchors.leftMargin: 10
            anchors.rightMargin: 8
            verticalAlignment: TextInput.AlignVCenter
            color: settingControl.definition.type === "color"
                ? Services.ShellConfig.accentColor : Services.ShellConfig.textPrimary
            selectionColor: Services.ShellConfig.accentColor
            font.family: "Red Hat Mono"
            font.pixelSize: 10
            text: controller.displayValue(settingControl.definition)
            onEditingFinished: {
                const value = text.trim();
                if (settingControl.definition.type === "color"
                        && !/^#[0-9a-fA-F]{6}$/.test(value)) {
                    text = controller.displayValue(settingControl.definition);
                    console.warn("SettingsWindow: use #RRGGBB for custom color");
                    return;
                }
                controller.setSetting(settingControl.definition.key, value);
            }
        }
    }

    Rectangle {
        id: actionControl
        visible: settingControl.definition.type === "action"
        width: 116
        height: 32
        radius: 11
        anchors.right: parent.right
        anchors.verticalCenter: parent.verticalCenter
        color: actionMouse.containsMouse
            ? Services.ShellConfig.accentWithAlpha(0.17)
            : Services.ShellConfig.bgPrimary
        border.width: 1
        border.color: Services.ShellConfig.borderSubtle

        Text {
            anchors.centerIn: parent
            text: "Ejecutar"
            color: Services.ShellConfig.accentColor
            font.family: "Red Hat Text"
            font.pixelSize: 10
        }

        MouseArea {
            id: actionMouse
            anchors.fill: parent
            hoverEnabled: true
            onClicked: controller.runAction(settingControl.definition.key)
        }
    }

    Rectangle {
        visible: settingControl.definition.type === "widgetEditor"
        width: 210
        height: 36
        radius: 12
        anchors.right: parent.right
        anchors.verticalCenter: parent.verticalCenter
        color: Services.ShellConfig.accentWithAlpha(0.18)
        border.width: 1
        border.color: Services.ShellConfig.accentColor

        Row {
            anchors.centerIn: parent
            spacing: 8

            Text {
                anchors.verticalCenter: parent.verticalCenter
                text: String.fromCodePoint(0xf00db)
                color: Services.ShellConfig.accentColor
                font.family: "Symbols Nerd Font"
                font.pixelSize: 15
            }

            Text {
                anchors.verticalCenter: parent.verticalCenter
                text: "Gestión de Widgets"
                color: Services.ShellConfig.accentColor
                font.family: "Red Hat Text"
                font.pixelSize: 10
                font.weight: Font.DemiBold
            }
        }

        MouseArea {
            anchors.fill: parent
            cursorShape: Qt.PointingHandCursor
            onClicked: controller.widgetEditorRequested()
        }
    }

    Rectangle {
        visible: settingControl.definition.type === "hardwareToggle"
        width: 82
        height: 30
        radius: 15
        anchors.right: parent.right
        anchors.verticalCenter: parent.verticalCenter
        color: controller.settingValue(settingControl.definition)
            ? Services.ShellConfig.accentWithAlpha(0.2) : Services.ShellConfig.bgHover
        border.width: 1
        border.color: Services.ShellConfig.borderSubtle

        Text {
            anchors.centerIn: parent
            text: controller.displayValue(settingControl.definition)
            color: Services.ShellConfig.textPrimary
            font.family: "Red Hat Text"
            font.pixelSize: 9
        }

        MouseArea {
            anchors.fill: parent
            onClicked: controller.runAction(settingControl.definition.key)
        }
    }

    Text {
        visible: settingControl.definition.type === "info"
        anchors.fill: parent
        verticalAlignment: Text.AlignVCenter
        text: settingControl.definition.description
        color: Services.ShellConfig.textSecondary
        font.family: "Red Hat Mono"
        font.pixelSize: 9
        wrapMode: Text.WordWrap
    }
}
