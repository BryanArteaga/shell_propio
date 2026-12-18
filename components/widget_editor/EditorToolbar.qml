import QtQuick
import "../../services" as Services
import QtQuick.Effects

Item {
    id: root
    required property var editor

    Rectangle {
        id: toolbar
        width: Math.min(parent.width - 40, 1160)
        height: 48
        radius: 16
        color: Services.ShellConfig.bgPrimary
        border.width: 1
        border.color: Services.ShellConfig.borderSubtle
        anchors {
            top: parent.top
            horizontalCenter: parent.horizontalCenter
            topMargin: 24
        }
        visible: editor.active
        z: 100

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
            shadowColor: "#99000000"
            shadowBlur: 0.65
            shadowVerticalOffset: 6
        }

        Row {
            anchors.fill: parent
            anchors.leftMargin: 10
            anchors.rightMargin: 10
            spacing: 6

            Text {
                width: 155
                height: parent.height
                verticalAlignment: Text.AlignVCenter
                text: "☰ Widgets de Escritorio"
                color: Services.ShellConfig.textPrimary
                font.family: "Red Hat Text"
                font.pixelSize: 12
                font.weight: Font.DemiBold
                elide: Text.ElideRight
            }

            Rectangle {
                id: typePicker
                width: 174
                height: 32
                anchors.verticalCenter: parent.verticalCenter
                radius: 10
                color: Services.ShellConfig.bgCard
                border.width: 1
                border.color: Services.ShellConfig.borderSubtle

                Text {
                    anchors.fill: parent
                    anchors.leftMargin: 10
                    anchors.rightMargin: 22
                    verticalAlignment: Text.AlignVCenter
                    text: editor.widgetLabel(editor.selectedWidgetType)
                    color: Services.ShellConfig.textPrimary
                    font.family: "Red Hat Text"
                    font.pixelSize: 9
                    elide: Text.ElideRight
                }

                Text {
                    anchors.right: parent.right
                    anchors.rightMargin: 8
                    anchors.verticalCenter: parent.verticalCenter
                    text: "⌄"
                    color: Services.ShellConfig.accentColor
                    font.pixelSize: 14
                }

                MouseArea {
                    anchors.fill: parent
                    onClicked: editor.addMenuOpen = !editor.addMenuOpen
                }
            }

            Rectangle {
                width: 34
                height: 32
                anchors.verticalCenter: parent.verticalCenter
                radius: 10
                color: Services.ShellConfig.accentColor

                Text {
                    anchors.centerIn: parent
                    text: "+"
                    color: Services.ShellConfig.textOnAccent
                    font.pixelSize: 21
                    font.weight: Font.Bold
                }

                MouseArea {
                    anchors.fill: parent
                    onClicked: editor.addWidget(editor.selectedWidgetType)
                }
            }

            Repeater {
                model: [
                    { icon: "󰆏", action: "duplicate", tip: "Duplicar" },
                    { icon: "󰁝", action: "front", tip: "Traer al frente" },
                    { icon: "󰁅", action: "back", tip: "Enviar atrás" },
                    { icon: "󰘞", action: "centerX", tip: "Centrar horizontalmente" },
                    { icon: "󰘟", action: "centerY", tip: "Centrar verticalmente" },
                    { icon: "󰒓", action: "settings", tip: "Ajustes rápidos" },
                    { icon: "󰈈", action: "visibility", tip: "Mostrar / Ocultar" },
                    { icon: "󰆴", action: "remove", tip: "Quitar" }
                ]

                delegate: Rectangle {
                    required property var modelData
                    width: 32
                    height: 32
                    anchors.verticalCenter: parent.verticalCenter
                    radius: 9
                    readonly property color dangerColor: Services.ShellConfig.themePolarity === "light"
                        ? "#d20f39" : "#f38ba8"
                    color: modelData.action === "remove"
                        ? Qt.rgba(dangerColor.r, dangerColor.g, dangerColor.b, 0.12)
                        : (actionMouse.containsMouse
                            ? Services.ShellConfig.accentWithAlpha(0.16)
                            : Services.ShellConfig.bgCard)
                    border.width: 1
                    border.color: modelData.action === "remove"
                        ? Qt.rgba(dangerColor.r, dangerColor.g, dangerColor.b, 0.25)
                        : Services.ShellConfig.borderSubtle
                    opacity: editor.selectedWidget ? 1 : 0.42

                    Text {
                        anchors.centerIn: parent
                        text: modelData.icon
                        color: modelData.action === "remove"
                            ? parent.dangerColor : Services.ShellConfig.textPrimary
                        font.family: "Symbols Nerd Font"
                        font.pixelSize: 14
                    }

                    MouseArea {
                        id: actionMouse
                        anchors.fill: parent
                        enabled: Boolean(editor.selectedWidget)
                        hoverEnabled: true
                        onClicked: {
                            switch (modelData.action) {
                            case "duplicate": editor.duplicateSelected(); break;
                            case "front": editor.changeZ(1); break;
                            case "back": editor.changeZ(-1); break;
                            case "centerX": editor.centerSelected(true); break;
                            case "centerY": editor.centerSelected(false); break;
                            case "settings":
                                editor.settingsPopoverOpen = !editor.settingsPopoverOpen;
                                break;
                            case "visibility": editor.toggleSelectedVisibility(); break;
                            case "remove": editor.removeSelected(); break;
                            }
                        }
                    }
                }
            }

            Rectangle {
                width: 68
                height: 32
                anchors.verticalCenter: parent.verticalCenter
                radius: 9
                color: editor.snapToGrid
                    ? Services.ShellConfig.accentWithAlpha(0.19)
                    : Services.ShellConfig.bgCard
                border.width: 1
                border.color: editor.snapToGrid
                    ? Services.ShellConfig.accentColor : Services.ShellConfig.borderSubtle

                Text {
                    anchors.centerIn: parent
                    text: "▦ Rejilla"
                    color: editor.snapToGrid
                        ? Services.ShellConfig.accentColor : Services.ShellConfig.textPrimary
                    font.family: "Red Hat Text"
                    font.pixelSize: 9
                }

                MouseArea {
                    anchors.fill: parent
                    onClicked: {
                        editor.snapToGrid = !editor.snapToGrid;
                        editor.gridVisible = editor.snapToGrid;
                    }
                }
            }

            Rectangle {
                width: 54
                height: 32
                anchors.verticalCenter: parent.verticalCenter
                radius: 9
                color: Services.ShellConfig.bgCard
                border.width: 1
                border.color: Services.ShellConfig.borderSubtle

                Text {
                    anchors.centerIn: parent
                    text: editor.gridStep + " px"
                    color: Services.ShellConfig.textPrimary
                    font.family: "Red Hat Mono"
                    font.pixelSize: 9
                }

                MouseArea {
                    anchors.fill: parent
                    onClicked: {
                        const steps = [8, 16, 24, 32];
                        const index = steps.indexOf(editor.gridStep);
                        editor.gridStep = steps[(index + 1) % steps.length];
                    }
                }
            }

            Rectangle {
                width: 72
                height: 32
                anchors.verticalCenter: parent.verticalCenter
                radius: 10
                color: Services.ShellConfig.accentColor

                Text {
                    anchors.centerIn: parent
                    text: "Hecho"
                    color: Services.ShellConfig.textOnAccent
                    font.family: "Red Hat Text"
                    font.pixelSize: 10
                    font.weight: Font.Bold
                }

                MouseArea {
                    anchors.fill: parent
                    onClicked: editor.editFinished()
                }
            }
        }
    }

    Rectangle {
        id: addMenu
        x: Math.max(20, toolbar.x + typePicker.x)
        y: toolbar.y + toolbar.height + 8
        width: 220
        height: Math.min(300, editor.widgetTypes.length * 38 + 12)
        radius: 14
        color: Services.ShellConfig.bgPrimary
        border.width: 1
        border.color: Services.ShellConfig.borderSubtle
        visible: editor.active && editor.addMenuOpen
        z: 110

        Column {
            anchors.fill: parent
            anchors.margins: 6
            spacing: 2

            Repeater {
                model: editor.widgetTypes

                delegate: Rectangle {
                    required property var modelData
                    width: parent.width
                    height: 34
                    radius: 8
                    color: editor.selectedWidgetType === modelData.id
                        ? Services.ShellConfig.accentWithAlpha(0.14) : "transparent"

                    Text {
                        anchors.fill: parent
                        anchors.leftMargin: 10
                        verticalAlignment: Text.AlignVCenter
                        text: modelData.label
                        color: editor.selectedWidgetType === modelData.id
                            ? Services.ShellConfig.accentColor : Services.ShellConfig.textPrimary
                        font.family: "Red Hat Text"
                        font.pixelSize: 10
                    }

                    MouseArea {
                        anchors.fill: parent
                        onClicked: {
                            editor.selectedWidgetType = modelData.id;
                            editor.addMenuOpen = false;
                        }
                    }
                }
            }
        }
    }

    Rectangle {
        id: settingsPopover
        width: 300
        height: 122
        radius: 14
        color: Services.ShellConfig.bgPrimary
        border.width: 1
        border.color: Services.ShellConfig.borderSubtle
        anchors.top: toolbar.bottom
        anchors.horizontalCenter: toolbar.horizontalCenter
        anchors.topMargin: 8
        visible: editor.active && editor.settingsPopoverOpen && editor.selectedWidget
        z: 110

        Column {
            anchors.fill: parent
            anchors.margins: 10
            spacing: 8

            Row {
                width: parent.width
                height: 26
                spacing: 6

                Text {
                    width: 70
                    height: parent.height
                    verticalAlignment: Text.AlignVCenter
                    text: "Ancho"
                    color: Services.ShellConfig.textSecondary
                    font.family: "Red Hat Text"
                    font.pixelSize: 10
                }
                Rectangle {
                    width: 30
                    height: 26
                    radius: 7
                    color: Services.ShellConfig.bgCard
                    Text { anchors.centerIn: parent; text: "−"; color: Services.ShellConfig.textPrimary }
                    MouseArea {
                        anchors.fill: parent
                        onClicked: editor.adjustSize("width", -16)
                    }
                }
                Text {
                    width: 48
                    height: parent.height
                    verticalAlignment: Text.AlignVCenter
                    horizontalAlignment: Text.AlignHCenter
                    text: editor.selectedWidget ? Math.round(editor.selectedWidget.width) + " px" : ""
                    color: Services.ShellConfig.accentColor
                    font.family: "Red Hat Mono"
                    font.pixelSize: 9
                }
                Rectangle {
                    width: 30
                    height: 26
                    radius: 7
                    color: Services.ShellConfig.bgCard
                    Text { anchors.centerIn: parent; text: "+"; color: Services.ShellConfig.textPrimary }
                    MouseArea {
                        anchors.fill: parent
                        onClicked: editor.adjustSize("width", 16)
                    }
                }
                Rectangle {
                    visible: editor.selectedWidget
                        && (editor.selectedWidget.type === "dot-clock"
                            || editor.selectedWidget.type === "depth-clock")
                    width: 58
                    height: 26
                    radius: 7
                    color: Services.ShellConfig.accentWithAlpha(0.14)
                    Text {
                        anchors.centerIn: parent
                        text: editor.selectedWidget
                            && editor.selectedWidget.use24Hour === false ? "12 h" : "24 h"
                        color: Services.ShellConfig.accentColor
                        font.family: "Red Hat Mono"
                        font.pixelSize: 9
                    }
                    MouseArea {
                        anchors.fill: parent
                        onClicked: editor.toggleClockFormat()
                    }
                }
            }

            Row {
                width: parent.width
                height: 26
                spacing: 6

                Text {
                    width: 70
                    height: parent.height
                    verticalAlignment: Text.AlignVCenter
                    text: "Alto"
                    color: Services.ShellConfig.textSecondary
                    font.family: "Red Hat Text"
                    font.pixelSize: 10
                }
                Rectangle {
                    width: 30
                    height: 26
                    radius: 7
                    color: Services.ShellConfig.bgCard
                    Text { anchors.centerIn: parent; text: "−"; color: Services.ShellConfig.textPrimary }
                    MouseArea {
                        anchors.fill: parent
                        onClicked: editor.adjustSize("height", -16)
                    }
                }
                Text {
                    width: 48
                    height: parent.height
                    verticalAlignment: Text.AlignVCenter
                    horizontalAlignment: Text.AlignHCenter
                    text: editor.selectedWidget
                        ? Math.round(editor.selectedWidget.height) + " px" : ""
                    color: Services.ShellConfig.accentColor
                    font.family: "Red Hat Mono"
                    font.pixelSize: 9
                }
                Rectangle {
                    width: 30
                    height: 26
                    radius: 7
                    color: Services.ShellConfig.bgCard
                    Text { anchors.centerIn: parent; text: "+"; color: Services.ShellConfig.textPrimary }
                    MouseArea {
                        anchors.fill: parent
                        onClicked: editor.adjustSize("height", 16)
                    }
                }
            }

            Row {
                width: parent.width
                height: 26
                spacing: 6

                Text {
                    width: 70
                    height: parent.height
                    verticalAlignment: Text.AlignVCenter
                    text: "Fondo"
                    color: Services.ShellConfig.textSecondary
                    font.family: "Red Hat Text"
                    font.pixelSize: 10
                }
                Rectangle {
                    width: 30
                    height: 26
                    radius: 7
                    color: Services.ShellConfig.bgCard
                    Text { anchors.centerIn: parent; text: "−"; color: Services.ShellConfig.textPrimary }
                    MouseArea {
                        anchors.fill: parent
                        onClicked: editor.adjustOpacity(-0.05)
                    }
                }
                Rectangle {
                    width: 124
                    height: 6
                    anchors.verticalCenter: parent.verticalCenter
                    radius: 3
                    color: Services.ShellConfig.borderSubtle
                    Rectangle {
                        width: parent.width * (editor.selectedWidget
                            ? Number(editor.selectedWidget.backgroundOpacity === undefined
                                ? 0.92 : editor.selectedWidget.backgroundOpacity) : 0.92)
                        height: parent.height
                        radius: 3
                        color: Services.ShellConfig.accentColor
                    }
                }
                Rectangle {
                    width: 30
                    height: 26
                    radius: 7
                    color: Services.ShellConfig.bgCard
                    Text { anchors.centerIn: parent; text: "+"; color: Services.ShellConfig.textPrimary }
                    MouseArea {
                        anchors.fill: parent
                        onClicked: editor.adjustOpacity(0.05)
                    }
                }
            }
        }
    }
}
