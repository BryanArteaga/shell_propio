import QtQuick
import QtQuick.Effects
import QtQuick.Layouts
import Quickshell
import Quickshell.Widgets
import "../services" as Services

Item {
    id: root

    required property var service
    property var parentWindow: null
    property bool open: false

    property color surfaceColor: Services.ShellConfig.bgPrimary
    property color textColor: Services.ShellConfig.textPrimary
    property color mutedColor: Services.ShellConfig.textSecondary
    property color bodyColor: Services.ShellConfig.textPrimary
    property color accentColor: Services.ShellConfig.accentColor
    property string fontFamily: "Red Hat Text"
    property string iconFontFamily: "Symbols Nerd Font"
    readonly property Item inputItem: bellButton

    onOpenChanged: {
        if (root.service) {
            root.service.centerOpen = root.open;
        }
    }

    implicitWidth: 28
    implicitHeight: 28
    width: 28
    height: 28

    // Discrete bell pill button matching right-side system capsules
    Item {
        id: bellButton
        anchors.fill: parent

        Rectangle {
            id: bellBg
            anchors.fill: parent
            radius: height / 2
            color: root.surfaceColor
            visible: false
            layer.enabled: true
        }

        MultiEffect {
            anchors.fill: bellBg
            source: bellBg
            autoPaddingEnabled: true
            shadowEnabled: true
            shadowColor: "#80000000"
            shadowBlur: 0.45
            shadowVerticalOffset: 3
            shadowHorizontalOffset: 0
        }

        Rectangle {
            anchors.fill: parent
            radius: height / 2
            color: Services.ShellConfig.accentWithAlpha(0.0941)
            opacity: (bellMouse.containsMouse || root.open) ? 1.0 : 0.0
            Behavior on opacity { NumberAnimation { duration: 120 } }
        }

        Text {
            anchors.centerIn: parent
            text: (root.service && root.service.dnd)
                ? String.fromCodePoint(0xf009b)
                : String.fromCodePoint(0xf009a)
            color: {
                if (root.open || bellMouse.containsMouse)
                    return root.accentColor;
                if (root.service && root.service.dnd)
                    return root.mutedColor;
                return root.textColor;
            }
            font.family: root.iconFontFamily
            font.pixelSize: 13

            Behavior on color { ColorAnimation { duration: 120 } }
        }

        // Unread lilac indicator dot
        Rectangle {
            visible: root.service !== null && root.service.unreadCount > 0
            width: 6
            height: 6
            radius: 3
            color: root.accentColor
            border.width: 1
            border.color: root.surfaceColor
            anchors {
                top: parent.top
                right: parent.right
                topMargin: 4
                rightMargin: 4
            }
        }

        MouseArea {
            id: bellMouse
            anchors.fill: parent
            hoverEnabled: true
            cursorShape: Qt.PointingHandCursor
            onClicked: {
                root.open = !root.open;
            }
        }
    }

    // Dropdown Notification Center
    PopupWindow {
        id: centerPopup
        visible: root.open && root.parentWindow !== null
        color: "transparent"
        grabFocus: true
        onClosed: root.open = false
        mask: Region {
            Region {
                item: panelBg
                radius: 20
            }
        }

        anchor.window: root.parentWindow
        anchor.item: bellButton
        anchor.edges: Edges.Bottom | Edges.Right
        anchor.gravity: Edges.Bottom | Edges.Left
        anchor.adjustment: PopupAdjustment.Slide
        anchor.margins.top: 8

        readonly property int listCount: root.service ? root.service.history.length : 0
        readonly property int contentHeight: Math.min(
            360,
            Math.max(110, listCount > 0 ? historyList.contentHeight : 110)
        )

        implicitWidth: 364
        implicitHeight: panelLayout.implicitHeight + 48

        Item {
            anchors.fill: parent
            focus: true
            Keys.onEscapePressed: root.open = false

            Rectangle {
                id: panelBg
                anchors {
                    fill: parent
                    leftMargin: 10
                    rightMargin: 10
                    topMargin: 4
                    bottomMargin: 14
                }
                radius: 20
                color: root.surfaceColor
                border.width: 1
                border.color: Services.ShellConfig.accentWithAlpha(0.1333)
                visible: false
                layer.enabled: true
            }

            MultiEffect {
                anchors.fill: panelBg
                source: panelBg
                autoPaddingEnabled: true
                shadowEnabled: true
                shadowColor: "#aa000000"
                shadowBlur: 0.55
                shadowVerticalOffset: 5
                shadowHorizontalOffset: 0
            }

            Rectangle {
                anchors.fill: panelBg
                radius: 20
                color: "transparent"
                border.width: 1
                border.color: Services.ShellConfig.accentWithAlpha(0.1333)
            }

            ColumnLayout {
                id: panelLayout
                anchors {
                    top: panelBg.top
                    left: panelBg.left
                    right: panelBg.right
                    margins: 16
                }
                spacing: 12

                // Header: Title + DND Switch + Clear All
                RowLayout {
                    Layout.fillWidth: true
                    spacing: 8

                    Text {
                        text: "Notificaciones"
                        color: root.textColor
                        font.family: root.fontFamily
                        font.pixelSize: 13
                        font.weight: Font.Bold
                    }

                    Rectangle {
                        visible: centerPopup.listCount > 0
                        height: 18
                        width: countLabel.implicitWidth + 10
                        radius: 9
                        color: Services.ShellConfig.accentWithAlpha(0.1333)

                        Text {
                            id: countLabel
                            anchors.centerIn: parent
                            text: String(centerPopup.listCount)
                            color: root.accentColor
                            font.family: root.fontFamily
                            font.pixelSize: 10
                            font.weight: Font.Bold
                        }
                    }

                    Item { Layout.fillWidth: true }

                    // Clear all button
                    Rectangle {
                        id: clearBtn
                        readonly property bool canClear: centerPopup.listCount > 0
                        height: 22
                        width: clearRow.implicitWidth + 14
                        radius: 11
                        color: (canClear && clearMouse.containsMouse) ? Services.ShellConfig.accentWithAlpha(0.1216) : Services.ShellConfig.accentWithAlpha(0.0627)
                        opacity: canClear ? 1.0 : 0.4

                        Behavior on color { ColorAnimation { duration: 120 } }

                        Row {
                            id: clearRow
                            anchors.centerIn: parent
                            spacing: 4

                            Text {
                                anchors.verticalCenter: parent.verticalCenter
                                text: String.fromCodePoint(0xf0159)
                                color: root.mutedColor
                                font.family: root.iconFontFamily
                                font.pixelSize: 12
                            }

                            Text {
                                anchors.verticalCenter: parent.verticalCenter
                                text: "Limpiar todo"
                                color: root.bodyColor
                                font.family: root.fontFamily
                                font.pixelSize: 11
                                font.weight: Font.Medium
                            }
                        }

                        MouseArea {
                            id: clearMouse
                            anchors.fill: parent
                            hoverEnabled: true
                            enabled: clearBtn.canClear
                            cursorShape: clearBtn.canClear ? Qt.PointingHandCursor : Qt.ArrowCursor
                            onClicked: {
                                if (root.service)
                                    root.service.clearHistory();
                            }
                        }
                    }
                }

                // DND Toggle Row
                Rectangle {
                    Layout.fillWidth: true
                    height: 36
                    radius: 12
                    color: Services.ShellConfig.accentWithAlpha(0.0510)
                    border.width: 1
                    border.color: (root.service && root.service.dnd) ? Services.ShellConfig.accentWithAlpha(0.2000) : Services.ShellConfig.accentWithAlpha(0.0706)

                    RowLayout {
                        anchors {
                            fill: parent
                            leftMargin: 12
                            rightMargin: 10
                        }
                        spacing: 8

                        Text {
                            text: String.fromCodePoint(0xf009b)
                            color: (root.service && root.service.dnd) ? root.accentColor : root.mutedColor
                            font.family: root.iconFontFamily
                            font.pixelSize: 14
                        }

                        Text {
                            Layout.fillWidth: true
                            text: "No molestar"
                            color: root.textColor
                            font.family: root.fontFamily
                            font.pixelSize: 12
                            font.weight: Font.Medium
                        }

                        // Switch track
                        Rectangle {
                            id: dndTrack
                            readonly property bool active: root.service !== null && root.service.dnd
                            width: 34
                            height: 18
                            radius: 9
                            color: active ? root.accentColor : Services.ShellConfig.borderMuted

                            Behavior on color { ColorAnimation { duration: 160 } }

                            Rectangle {
                                width: 14
                                height: 14
                                radius: 7
                                y: 2
                                x: dndTrack.active ? (parent.width - width - 2) : 2
                                color: dndTrack.active
                                    ? Services.ShellConfig.textOnPrimary
                                    : Services.ShellConfig.textPrimary

                                Behavior on x {
                                    NumberAnimation {
                                        duration: 160
                                        easing.type: Easing.OutCubic
                                    }
                                }
                            }

                            MouseArea {
                                anchors.fill: parent
                                cursorShape: Qt.PointingHandCursor
                                onClicked: {
                                    if (root.service)
                                        root.service.dnd = !root.service.dnd;
                                }
                            }
                        }
                    }
                }

                // Conflict warning (if another daemon holds org.freedesktop.Notifications)
                Rectangle {
                    visible: root.service !== null && root.service.conflictDetected
                    Layout.fillWidth: true
                    height: 34
                    radius: 10
                    color: "#1af38ba8"
                    border.width: 1
                    border.color: "#44f38ba8"

                    RowLayout {
                        anchors {
                            fill: parent
                            leftMargin: 10
                            rightMargin: 10
                        }
                        spacing: 6

                        Text {
                            Layout.fillWidth: true
                            text: "Otro daemon activo (" + (root.service ? root.service.conflictInfo : "") + ")"
                            color: "#f38ba8"
                            font.family: root.fontFamily
                            font.pixelSize: 11
                            elide: Text.ElideRight
                        }

                        Text {
                            text: "Reintentar"
                            color: Services.ShellConfig.textPrimary
                            font.family: root.fontFamily
                            font.pixelSize: 11
                            font.weight: Font.DemiBold

                            MouseArea {
                                anchors.fill: parent
                                cursorShape: Qt.PointingHandCursor
                                onClicked: root.service.checkServerAvailability()
                            }
                        }
                    }
                }

                // Notification History List
                Item {
                    Layout.fillWidth: true
                    Layout.preferredHeight: centerPopup.contentHeight

                    Column {
                        anchors.centerIn: parent
                        spacing: 6
                        visible: centerPopup.listCount === 0

                        Text {
                            anchors.horizontalCenter: parent.horizontalCenter
                            text: (root.service && root.service.dnd)
                                ? String.fromCodePoint(0xf009b)
                                : String.fromCodePoint(0xf009c)
                            color: Services.ShellConfig.borderMuted
                            font.family: root.iconFontFamily
                            font.pixelSize: 26
                        }

                        Text {
                            anchors.horizontalCenter: parent.horizontalCenter
                            text: (root.service && root.service.dnd)
                                ? "No molestar activado"
                                : "Sin notificaciones"
                            color: root.mutedColor
                            font.family: root.fontFamily
                            font.pixelSize: 12
                        }
                    }

                    ListView {
                        id: historyList
                        anchors.fill: parent
                        visible: centerPopup.listCount > 0
                        clip: true
                        spacing: 8
                        boundsBehavior: Flickable.StopAtBounds
                        model: root.service ? root.service.history : []

                        delegate: Rectangle {
                            id: histCard
                            required property var modelData
                            width: historyList.width
                            height: histContent.implicitHeight + 18
                            radius: 14
                            color: Services.ShellConfig.accentWithAlpha(0.0549)
                            border.width: 1
                            border.color: histHover.hovered ? Services.ShellConfig.accentWithAlpha(0.2000) : Services.ShellConfig.accentWithAlpha(0.0784)

                            Behavior on border.color { ColorAnimation { duration: 120 } }

                            HoverHandler { id: histHover }

                            RowLayout {
                                id: histContent
                                anchors {
                                    left: parent.left
                                    right: parent.right
                                    top: parent.top
                                    margins: 10
                                }
                                spacing: 10

                                // App icon or fallback
                                Item {
                                    Layout.preferredWidth: 28
                                    Layout.preferredHeight: 28
                                    Layout.alignment: Qt.AlignTop

                                    readonly property bool hasValidIcon: histCard.modelData.iconSource !== ""
                                        && histIcon.status === Image.Ready

                                    Rectangle {
                                        anchors.fill: parent
                                        radius: 8
                                        color: Services.ShellConfig.accentWithAlpha(0.0941)
                                        visible: !parent.hasValidIcon
                                    }

                                    Text {
                                        anchors.centerIn: parent
                                        visible: !parent.hasValidIcon
                                        text: String.fromCodePoint(0xf009a)
                                        color: root.accentColor
                                        font.family: root.iconFontFamily
                                        font.pixelSize: 14
                                    }

                                    ClippingRectangle {
                                        anchors.fill: parent
                                        radius: 8
                                        color: "transparent"
                                        visible: parent.hasValidIcon

                                        IconImage {
                                            id: histIcon
                                            anchors.fill: parent
                                            source: histCard.modelData.iconSource
                                            mipmap: true
                                        }
                                    }
                                }

                                ColumnLayout {
                                    Layout.fillWidth: true
                                    spacing: 2

                                    RowLayout {
                                        Layout.fillWidth: true
                                        spacing: 6

                                        Text {
                                            Layout.fillWidth: true
                                            text: histCard.modelData.summary
                                            color: root.textColor
                                            font.family: root.fontFamily
                                            font.pixelSize: 12
                                            font.weight: Font.DemiBold
                                            elide: Text.ElideRight
                                        }

                                        Text {
                                            text: histCard.modelData.timeStr
                                            color: root.mutedColor
                                            font.family: root.fontFamily
                                            font.pixelSize: 10
                                        }

                                        Text {
                                            text: "×"
                                            color: rmMouse.containsMouse ? root.textColor : root.mutedColor
                                            font.family: root.fontFamily
                                            font.pixelSize: 13
                                            leftPadding: 2

                                            MouseArea {
                                                id: rmMouse
                                                anchors.fill: parent
                                                hoverEnabled: true
                                                cursorShape: Qt.PointingHandCursor
                                                onClicked: root.service.removeHistoryItem(histCard.modelData.uid)
                                            }
                                        }
                                    }

                                    Text {
                                        Layout.fillWidth: true
                                        visible: text.length > 0
                                        text: histCard.modelData.body
                                        color: root.bodyColor
                                        font.family: root.fontFamily
                                        font.pixelSize: 11
                                        textFormat: Text.StyledText
                                        wrapMode: Text.Wrap
                                        maximumLineCount: 2
                                        elide: Text.ElideRight
                                    }
                                }
                            }
                        }
                    }
                }
            }
        }
    }
}
