import QtQuick
import QtQuick.Layouts
import ".." as Components
import "../../services" as Services

Item {
    id: root

    property var mediaService: null
    property var systemMetrics: null
    property int currentTab: 0
    property bool showProgress: true
    property string fontFamily: "Red Hat Text"
    property string iconFontFamily: "Symbols Nerd Font"
    property color textColor: Services.ShellConfig.textPrimary
    property color mutedColor: Services.ShellConfig.textSecondary
    property color accentColor: Services.ShellConfig.accentColor
    readonly property bool mediaPlayerHovered: mediaPlayer.pointerInside

    implicitWidth: 600
    implicitHeight: 280

    function stepTab(direction) {
        currentTab = (currentTab + direction + 3) % 3;
    }

    Item {
        id: safeArea
        anchors {
            left: parent.left
            right: parent.right
            top: parent.top
            bottom: parent.bottom
            leftMargin: 28
            rightMargin: 28
            topMargin: 8
            bottomMargin: 18
        }
    }

    Item {
        id: tabRow
        anchors {
            left: safeArea.left
            right: safeArea.right
            top: safeArea.top
        }
        height: 38

        Row {
            anchors.fill: parent

            Repeater {
                model: [
                    { label: "Dashboard", icon: 0xf056e },
                    { label: "Media", icon: 0xf0388 },
                    { label: "Sistema", icon: 0xf035b }
                ]

                delegate: Item {
                    id: tabItem
                    required property int index
                    required property var modelData
                    width: tabRow.width / 3
                    height: tabRow.height

                    Row {
                        anchors.centerIn: parent
                        spacing: 6

                        Text {
                            text: String.fromCodePoint(tabItem.modelData.icon)
                            color: root.currentTab === tabItem.index ? root.accentColor : root.mutedColor
                            font.family: root.iconFontFamily
                            font.pixelSize: 13
                        }

                        Text {
                            text: tabItem.modelData.label
                            color: root.currentTab === tabItem.index ? root.textColor : root.mutedColor
                            font.family: root.fontFamily
                            font.pixelSize: 10
                            font.weight: root.currentTab === tabItem.index ? Font.DemiBold : Font.Normal
                        }
                    }

                    MouseArea {
                        anchors.fill: parent
                        cursorShape: Qt.PointingHandCursor
                        onClicked: root.currentTab = tabItem.index
                    }
                }
            }
        }

        Rectangle {
            y: parent.height - 2
            width: 72
            height: 2
            radius: 1
            color: root.accentColor
            x: root.currentTab * (parent.width / 3)
                + (parent.width / 3 - width) / 2
            Behavior on x {
                NumberAnimation {
                    duration: 180
                    easing.type: Easing.OutCubic
                }
            }
        }
    }

    Item {
        id: pageHost
        anchors {
            left: safeArea.left
            right: safeArea.right
            top: tabRow.bottom
            bottom: safeArea.bottom
            topMargin: 14
        }

        Components.DashboardView {
            anchors.fill: parent
            mediaService: root.mediaService
            metrics: root.systemMetrics
            fontFamily: root.fontFamily
            active: root.currentTab === 0
            visible: active || opacity > 0.01
            opacity: active ? 1 : 0
            enabled: active
            transform: Translate {
                x: root.currentTab === 0 ? 0 : (root.currentTab > 0 ? -10 : 10)
                Behavior on x {
                    NumberAnimation {
                        duration: 150
                        easing.type: Easing.OutCubic
                    }
                }
            }
            Behavior on opacity {
                NumberAnimation { duration: 150 }
            }
        }

        Components.MediaPlayerView {
            id: mediaPlayer
            anchors.fill: parent
            mediaService: root.mediaService
            fontFamily: root.fontFamily
            showProgress: root.showProgress
            active: root.currentTab === 1
            visible: active || opacity > 0.01
            opacity: active ? 1 : 0
            enabled: active
            transform: Translate {
                x: root.currentTab === 1 ? 0 : (root.currentTab > 1 ? -10 : 10)
                Behavior on x {
                    NumberAnimation {
                        duration: 150
                        easing.type: Easing.OutCubic
                    }
                }
            }
            Behavior on opacity {
                NumberAnimation { duration: 150 }
            }
        }

        Components.SystemMetricsView {
            anchors.fill: parent
            metrics: root.systemMetrics
            fontFamily: root.fontFamily
            active: root.currentTab === 2
            visible: active || opacity > 0.01
            opacity: active ? 1 : 0
            enabled: active
            transform: Translate {
                x: root.currentTab === 2 ? 0 : (root.currentTab > 2 ? -10 : 10)
                Behavior on x {
                    NumberAnimation {
                        duration: 150
                        easing.type: Easing.OutCubic
                    }
                }
            }
            Behavior on opacity {
                NumberAnimation { duration: 150 }
            }
        }

    }
}
