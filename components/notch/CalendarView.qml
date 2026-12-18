import QtQuick
import QtQuick.Layouts
import "../../services" as Services

Item {
    id: root

    property color textColor: Services.ShellConfig.textPrimary
    property color mutedColor: Services.ShellConfig.textSecondary
    property color accentColor: Services.ShellConfig.accentColor
    property string fontFamily: "Red Hat Text"
    property string iconFontFamily: "Symbols Nerd Font"

    implicitWidth: 250
    implicitHeight: 190

    Rectangle {
        id: calendarCard
        anchors.fill: parent
        radius: 16
        color: Services.ShellConfig.bgCard
        border.width: 1
        border.color: Services.ShellConfig.borderSubtle

        property int shownYear: new Date().getFullYear()
        property int shownMonth: new Date().getMonth()
        property var todayDate: new Date()
        readonly property int todayDay: todayDate.getDate()
        readonly property int todayMonth: todayDate.getMonth()
        readonly property int todayYear: todayDate.getFullYear()
        readonly property var monthNames: [
            "Enero", "Febrero", "Marzo", "Abril", "Mayo", "Junio",
            "Julio", "Agosto", "Septiembre", "Octubre", "Noviembre", "Diciembre"
        ]

        function shiftMonth(amount) {
            const next = new Date(shownYear, shownMonth + amount, 1);
            shownYear = next.getFullYear();
            shownMonth = next.getMonth();
        }

        function dateAt(index) {
            const firstDay = (new Date(shownYear, shownMonth, 1).getDay() + 6) % 7;
            return new Date(shownYear, shownMonth, index - firstDay + 1);
        }

        Timer {
            interval: 60000
            repeat: true
            running: true
            onTriggered: calendarCard.todayDate = new Date()
        }

        ColumnLayout {
            anchors.fill: parent
            anchors.margins: 12
            spacing: 5

            RowLayout {
                Layout.fillWidth: true
                spacing: 8

                Text {
                    text: String.fromCodePoint(0xf0141)
                    color: root.mutedColor
                    font.family: root.iconFontFamily
                    font.pixelSize: 15
                    MouseArea {
                        anchors.fill: parent
                        anchors.margins: -5
                        cursorShape: Qt.PointingHandCursor
                        onClicked: calendarCard.shiftMonth(-1)
                    }
                }

                Text {
                    Layout.fillWidth: true
                    horizontalAlignment: Text.AlignHCenter
                    text: calendarCard.monthNames[calendarCard.shownMonth]
                        + " " + calendarCard.shownYear
                    color: root.textColor
                    font.family: root.fontFamily
                    font.pixelSize: 12
                    font.weight: Font.DemiBold
                }

                Text {
                    text: String.fromCodePoint(0xf0142)
                    color: root.mutedColor
                    font.family: root.iconFontFamily
                    font.pixelSize: 15
                    MouseArea {
                        anchors.fill: parent
                        anchors.margins: -5
                        cursorShape: Qt.PointingHandCursor
                        onClicked: calendarCard.shiftMonth(1)
                    }
                }
            }

            RowLayout {
                Layout.fillWidth: true
                spacing: 0
                Repeater {
                    model: ["L", "M", "X", "J", "V", "S", "D"]
                    delegate: Text {
                        required property string modelData
                        Layout.fillWidth: true
                        horizontalAlignment: Text.AlignHCenter
                        text: modelData
                        color: root.mutedColor
                        font.family: root.fontFamily
                        font.pixelSize: 9
                        font.weight: Font.DemiBold
                    }
                }
            }

            GridLayout {
                Layout.fillWidth: true
                Layout.fillHeight: true
                columns: 7
                rowSpacing: 0
                columnSpacing: 0

                Repeater {
                    model: 42
                    delegate: Item {
                        required property int index
                        Layout.fillWidth: true
                        Layout.fillHeight: true

                        readonly property var dayDate: calendarCard.dateAt(index)
                        readonly property bool isCurrentMonth: dayDate.getMonth() === calendarCard.shownMonth
                            && dayDate.getFullYear() === calendarCard.shownYear
                        readonly property bool isToday: dayDate.getDate() === calendarCard.todayDay
                            && dayDate.getMonth() === calendarCard.todayMonth
                            && dayDate.getFullYear() === calendarCard.todayYear

                        Rectangle {
                            anchors.centerIn: parent
                            width: Math.max(0, Math.min(28, parent.height - 2))
                            height: width
                            radius: width / 2
                            color: root.accentColor
                            visible: parent.isToday
                        }

                        Text {
                            anchors.centerIn: parent
                            text: String(parent.dayDate.getDate())
                            color: parent.isToday ? Services.ShellConfig.textOnPrimary
                                : (parent.isCurrentMonth ? root.textColor : root.mutedColor)
                            font.family: root.fontFamily
                            font.pixelSize: 10
                            font.weight: parent.isToday ? Font.Bold : Font.Normal
                        }
                    }
                }
            }
        }
    }
}
