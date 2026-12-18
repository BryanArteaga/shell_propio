import QtQuick
import QtQuick.Layouts
import "../../services" as Services

Item {
    id: root

    property var metrics: null
    property bool active: false
    property color textColor: Services.ShellConfig.textPrimary
    property color mutedColor: Services.ShellConfig.textSecondary
    property color accentColor: Services.ShellConfig.accentColor
    property string fontFamily: "Red Hat Text"
    property string iconFontFamily: "Symbols Nerd Font"

    GridLayout {
        anchors.fill: parent
        columns: 2
        rowSpacing: 12
        columnSpacing: 12

        Repeater {
            model: [
                {
                    title: "CPU",
                    icon: 0xf1085,
                    value: root.metrics && root.metrics.ready
                        ? Math.round(root.metrics.cpuPercent) + "%" : "0%",
                    detail: root.metrics && root.metrics.ready ? "Uso actual" : "Actualizando…",
                    percent: root.metrics ? root.metrics.cpuPercent : 0,
                    progress: true
                },
                {
                    title: "Memoria RAM",
                    icon: 0xf035b,
                    value: root.metrics && root.metrics.ready
                        ? Math.round(root.metrics.memoryPercent) + "%" : "0%",
                    detail: root.metrics && root.metrics.ready
                        ? Math.round(root.metrics.memoryUsedMb) + " / "
                            + Math.round(root.metrics.memoryTotalMb) + " MB"
                        : "Actualizando…",
                    percent: root.metrics ? root.metrics.memoryPercent : 0,
                    progress: true
                },
                {
                    title: "Temperatura",
                    icon: 0xf050f,
                    value: root.metrics && root.metrics.temperatureC >= 0
                        ? root.metrics.temperatureC.toFixed(1) + " °C" : "N/D",
                    detail: root.metrics && root.metrics.temperatureC >= 0
                        ? "Sensor térmico" : "Sin sensor térmico",
                    percent: root.metrics
                        ? Math.max(0, Math.min(100, root.metrics.temperatureC)) : 0,
                    progress: root.metrics && root.metrics.temperatureC >= 0
                },
                {
                    title: "Almacenamiento /",
                    icon: 0xf02ca,
                    value: root.metrics && root.metrics.diskTotalGb > 0
                        ? Math.round(root.metrics.diskPercent) + "%" : "0%",
                    detail: root.metrics && root.metrics.diskTotalGb > 0
                        ? root.metrics.diskUsedGb.toFixed(1) + " / "
                            + root.metrics.diskTotalGb.toFixed(1) + " GB"
                        : "Actualizando…",
                    percent: root.metrics ? root.metrics.diskPercent : 0,
                    progress: root.metrics && root.metrics.diskTotalGb > 0
                }
            ]

            delegate: Rectangle {
                id: metricCard
                required property var modelData
                Layout.fillWidth: true
                Layout.fillHeight: true
                Layout.minimumWidth: 0
                radius: 16
                color: Services.ShellConfig.bgCard
                border.width: 1
                border.color: Services.ShellConfig.borderSubtle

                ColumnLayout {
                    anchors.fill: parent
                    anchors.margins: 12
                    spacing: 1

                    RowLayout {
                        Layout.fillWidth: true
                        spacing: 6

                        Text {
                            text: String.fromCodePoint(metricCard.modelData.icon)
                            color: root.accentColor
                            font.family: root.iconFontFamily
                            font.pixelSize: 12
                        }

                        Text {
                            Layout.fillWidth: true
                            text: metricCard.modelData.title
                            color: root.mutedColor
                            font.family: root.fontFamily
                            font.pixelSize: 10
                            elide: Text.ElideRight
                        }
                    }

                    Text {
                        Layout.fillWidth: true
                        text: metricCard.modelData.value
                        color: root.textColor
                        font.family: root.fontFamily
                        font.pixelSize: 18
                        font.weight: Font.Bold
                        elide: Text.ElideRight
                    }

                    Text {
                        Layout.fillWidth: true
                        text: metricCard.modelData.detail
                        color: root.mutedColor
                        font.family: root.fontFamily
                        font.pixelSize: 9
                        elide: Text.ElideRight
                    }

                    Item { Layout.fillHeight: true }

                    Rectangle {
                        Layout.fillWidth: true
                        height: 3
                        radius: 2
                        color: Services.ShellConfig.borderMuted
                        visible: metricCard.modelData.progress

                        Rectangle {
                            width: parent.width * Math.max(0,
                                Math.min(1, metricCard.modelData.percent / 100))
                            height: parent.height
                            radius: 2
                            color: root.accentColor
                        }
                    }
                }
            }
        }
    }
}
