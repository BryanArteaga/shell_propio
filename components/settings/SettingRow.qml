import QtQuick
import QtQuick.Layouts
import Quickshell
import "../../services" as Services
import "./" as SettingsParts

Rectangle {
    id: settingRow
    required property var modelData
    required property var controller
    height: modelData.type === "sectionHeader" ? 34
        : (modelData.type === "trayCard" ? 112
            : (modelData.type === "info" ? 76 : 68))
    radius: 14
    color: modelData.type === "sectionHeader"
        ? "transparent" : Services.ShellConfig.bgCard
    border.width: modelData.type === "sectionHeader" ? 0 : 1
    border.color: Services.ShellConfig.borderSubtle

    Row {
        visible: settingRow.modelData.type === "sectionHeader"
        anchors.fill: parent
        anchors.leftMargin: 8
        spacing: 9

        Rectangle {
            anchors.verticalCenter: parent.verticalCenter
            width: 24
            height: 24
            radius: 8
            color: Services.ShellConfig.accentWithAlpha(0.13)

            Text {
                anchors.centerIn: parent
                text: String(settingRow.modelData.icon || "")
                color: Services.ShellConfig.accentColor
                font.family: "Symbols Nerd Font"
                font.pixelSize: 13
            }
        }

        Text {
            anchors.verticalCenter: parent.verticalCenter
            text: settingRow.modelData.label
            color: Services.ShellConfig.textPrimary
            font.family: "Red Hat Text"
            font.pixelSize: 11
            font.weight: Font.DemiBold
        }
    }

    ColumnLayout {
        visible: settingRow.modelData.type === "trayCard"
        anchors.fill: parent
        anchors.margins: 12
        spacing: 5

        RowLayout {
            Layout.fillWidth: true
            Layout.preferredHeight: 24
            spacing: 8

            Text {
                text: String.fromCodePoint(0xf00a)
                color: Services.ShellConfig.accentColor
                font.family: "Symbols Nerd Font"
                font.pixelSize: 14
            }

            Text {
                Layout.fillWidth: true
                text: settingRow.modelData.label
                color: Services.ShellConfig.textPrimary
                font.family: "Red Hat Text"
                font.pixelSize: 11
                font.weight: Font.DemiBold
            }

            Text {
                text: controller.trayEntries.length + " activas"
                color: Services.ShellConfig.accentColor
                font.family: "Red Hat Mono"
                font.pixelSize: 9
            }
        }

        Text {
            Layout.fillWidth: true
            text: controller.trayEntries.length > 0
                ? "Apps que eligieron mantenerse en la bandeja."
                : "No hay aplicaciones registradas en la bandeja."
            color: Services.ShellConfig.textSecondary
            font.family: "Red Hat Text"
            font.pixelSize: 9
        }

        Flow {
            Layout.fillWidth: true
            Layout.preferredHeight: 28
            spacing: 5
            visible: controller.trayEntries.length > 0

            Repeater {
                model: controller.trayEntries.slice(0, 4)
                delegate: Rectangle {
                    id: trayAppChip
                    required property var modelData
                    property string appName: String(
                        modelData.title || modelData.tooltipTitle
                            || modelData.id || "Aplicación")
                    width: Math.min(150,
                        trayChipLabel.implicitWidth + 32)
                    height: 25
                    radius: 9
                    color: Services.ShellConfig.bgPrimary
                    border.width: 1
                    border.color: Services.ShellConfig.borderSubtle

                    Image {
                        id: trayChipIcon
                        anchors.left: parent.left
                        anchors.leftMargin: 6
                        anchors.verticalCenter: parent.verticalCenter
                        width: 14
                        height: 14
                        source: trayAppChip.modelData.icon
                        sourceSize: Qt.size(
                            Math.ceil(width * Screen.devicePixelRatio * 2),
                            Math.ceil(height * Screen.devicePixelRatio * 2))
                        fillMode: Image.PreserveAspectFit
                        smooth: true
                        mipmap: true
                        asynchronous: true
                        visible: status === Image.Ready
                    }

                    Text {
                        id: trayChipLabel
                        anchors.left: parent.left
                        anchors.leftMargin: trayChipIcon.visible
                            ? 24 : 8
                        anchors.right: parent.right
                        anchors.rightMargin: 6
                        anchors.verticalCenter: parent.verticalCenter
                        text: trayAppChip.appName
                        color: Services.ShellConfig.textPrimary
                        font.family: "Red Hat Text"
                        font.pixelSize: 8
                        elide: Text.ElideRight
                    }
                }
            }

            Rectangle {
                visible: controller.trayEntries.length > 4
                width: 56
                height: 25
                radius: 9
                color: Services.ShellConfig.accentWithAlpha(0.13)
                Text {
                    anchors.centerIn: parent
                    text: "+" + (controller.trayEntries.length - 4)
                    color: Services.ShellConfig.accentColor
                    font.family: "Red Hat Mono"
                    font.pixelSize: 8
                }
            }
        }
    }

    Column {
        visible: settingRow.modelData.type !== "sectionHeader"
            && settingRow.modelData.type !== "trayCard"
        anchors {
            left: parent.left
            right: parent.right
            verticalCenter: parent.verticalCenter
            leftMargin: 13
            rightMargin: 258
        }
        spacing: 3

        Text {
            width: parent.width
            text: settingRow.modelData.label
            color: Services.ShellConfig.textPrimary
            font.family: "Red Hat Text"
            font.pixelSize: 11
            font.weight: Font.Medium
            elide: Text.ElideRight
        }

        Text {
            width: parent.width
            text: settingRow.modelData.description
            color: Services.ShellConfig.textSecondary
            font.family: "Red Hat Text"
            font.pixelSize: 9
            wrapMode: Text.WordWrap
            maximumLineCount: 2
            elide: Text.ElideRight
        }
    }

    SettingsParts.SettingControl {
        definition: settingRow.modelData
        controller: settingRow.controller
    }
}
