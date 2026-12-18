import QtQuick
import QtQuick.Effects
import QtQuick.Layouts
import Quickshell
import Quickshell.Wayland
import Quickshell.Widgets
import "../../services" as Services

PanelWindow {
    id: root

    required property var service
    property string fontFamily: "Red Hat Text"
    property string iconFontFamily: "Symbols Nerd Font"
    property color surfaceColor: Services.ShellConfig.bgPrimary
    property color accentColor: Services.ShellConfig.accentColor
    property color bodyColor: Services.ShellConfig.textPrimary

    anchors {
        top: root.service.popupPosition !== "bottom-right"
        bottom: root.service.popupPosition === "bottom-right"
        left: root.service.popupPosition === "top-center"
        right: root.service.popupPosition === "top-center"
            || root.service.popupPosition === "top-right"
            || root.service.popupPosition === "bottom-right"
    }

    margins {
        top: root.service.popupPosition !== "bottom-right" ? 46 : 0
        bottom: root.service.popupPosition === "bottom-right" ? 16 : 0
        right: root.service.popupPosition === "top-center" ? 0 : 16
        left: root.service.popupPosition === "top-center" ? 0 : 16
    }

    color: "transparent"
    exclusionMode: ExclusionMode.Ignore
    visible: service !== null && service.activePopups.length > 0

    WlrLayershell.namespace: "shell-propio-notifications"
    WlrLayershell.layer: WlrLayer.Overlay
    WlrLayershell.keyboardFocus: WlrKeyboardFocus.None

    implicitWidth: 364
    implicitHeight: Math.max(1, popupColumn.implicitHeight + 24)

    // Empty area around cards passes clicks through
    mask: Region {
        Region {
            item: popupColumn
            radius: 18
        }
    }

    Column {
        id: popupColumn
        width: 340
        spacing: 10
        anchors {
            top: root.service.popupPosition !== "bottom-right" ? parent.top : undefined
            bottom: root.service.popupPosition === "bottom-right" ? parent.bottom : undefined
            horizontalCenter: root.service.popupPosition === "top-center"
                ? parent.horizontalCenter : undefined
            right: root.service.popupPosition === "top-center" ? undefined : parent.right
            topMargin: 2
            bottomMargin: 2
            rightMargin: 4
        }

        Repeater {
            model: root.service ? root.service.activePopups : []

            delegate: Item {
                id: cardSlot
                required property var modelData
                width: popupColumn.width
                height: cardContainer.height
                implicitHeight: cardContainer.implicitHeight

                readonly property bool isClosing: modelData.closing === true
                property bool entered: false
                property real remainingMs: root.service.defaultTimeoutMs
                readonly property bool hovered: cardHover.hovered

                Component.onCompleted: {
                    entered = true;
                }

                Timer {
                    id: expireTick
                    interval: 50
                    repeat: true
                    running: !cardSlot.hovered && !cardSlot.isClosing
                    onTriggered: {
                        cardSlot.remainingMs = Math.max(0, cardSlot.remainingMs - interval);
                        if (cardSlot.remainingMs <= 0) {
                            stop();
                            root.service.expirePopup(cardSlot.modelData.uid);
                        }
                    }
                }

                HoverHandler {
                    id: cardHover
                }

                Item {
                    id: cardContainer
                    width: parent.width
                    implicitHeight: cardContent.implicitHeight + 26
                    height: implicitHeight

                    x: (cardSlot.entered && !cardSlot.isClosing) ? 0 : 36
                    opacity: (cardSlot.entered && !cardSlot.isClosing) ? 1.0 : 0.0

                    Behavior on x {
                        NumberAnimation {
                            duration: cardSlot.isClosing ? 200 : 240
                            easing.type: cardSlot.isClosing ? Easing.InCubic : Easing.OutCubic
                        }
                    }

                    Behavior on opacity {
                        NumberAnimation {
                            duration: cardSlot.isClosing ? 180 : 220
                        }
                    }

                    Rectangle {
                        id: cardBg
                        anchors.fill: parent
                        radius: 18
                        color: root.surfaceColor
                        visible: false
                        layer.enabled: true
                    }

                    MultiEffect {
                        anchors.fill: cardBg
                        source: cardBg
                        autoPaddingEnabled: true
                        shadowEnabled: true
                        shadowColor: "#99000000"
                        shadowBlur: 0.5
                        shadowVerticalOffset: 4
                        shadowHorizontalOffset: 0
                    }

                    // Clipped rounded card border + lilac remaining-time progress bar
                    ClippingRectangle {
                        anchors.fill: parent
                        radius: 18
                        color: "transparent"
                        contentUnderBorder: true
                        border.width: 1
                        border.color: cardSlot.hovered ? Services.ShellConfig.accentWithAlpha(0.3333) : Services.ShellConfig.accentWithAlpha(0.1490)

                        Behavior on border.color {
                            ColorAnimation { duration: 150 }
                        }

                        Rectangle {
                            id: progressBar
                            anchors {
                                left: parent.left
                                bottom: parent.bottom
                            }
                            height: 2
                            width: parent.width * (cardSlot.remainingMs / root.service.defaultTimeoutMs)
                            color: root.accentColor
                            opacity: 0.85

                            Behavior on width {
                                NumberAnimation { duration: 50 }
                            }
                        }
                    }

                    ColumnLayout {
                        id: cardContent
                        anchors {
                            left: parent.left
                            right: parent.right
                            top: parent.top
                            leftMargin: 14
                            rightMargin: 14
                            topMargin: 12
                        }
                        spacing: 8

                        RowLayout {
                            Layout.fillWidth: true
                            spacing: 11

                            // App icon or fallback bell badge
                            Item {
                                Layout.preferredWidth: 36
                                Layout.preferredHeight: 36
                                Layout.alignment: Qt.AlignTop

                                readonly property bool hasValidIcon: cardSlot.modelData.iconSource !== ""
                                    && popupIcon.status === Image.Ready

                                Rectangle {
                                    anchors.fill: parent
                                    radius: 11
                                    color: Services.ShellConfig.accentWithAlpha(0.0863)
                                    border.width: 1
                                    border.color: Services.ShellConfig.accentWithAlpha(0.1490)
                                    visible: !parent.hasValidIcon
                                }

                                Text {
                                    anchors.centerIn: parent
                                    visible: !parent.hasValidIcon
                                    text: String.fromCodePoint(0xf009a)
                                    color: root.accentColor
                                    font.family: root.iconFontFamily
                                    font.pixelSize: 17
                                }

                                ClippingRectangle {
                                    anchors.fill: parent
                                    radius: 10
                                    color: "transparent"
                                    visible: parent.hasValidIcon

                                    IconImage {
                                        id: popupIcon
                                        anchors.fill: parent
                                        source: cardSlot.modelData.iconSource
                                        mipmap: true
                                    }
                                }
                            }

                            ColumnLayout {
                                Layout.fillWidth: true
                                spacing: 3

                                RowLayout {
                                    Layout.fillWidth: true
                                    spacing: 6

                                    Text {
                                        Layout.fillWidth: true
                                        text: cardSlot.modelData.summary
                                        color: Services.ShellConfig.textPrimary
                                        font.family: root.fontFamily
                                        font.pixelSize: 13
                                        font.weight: Font.Bold
                                        elide: Text.ElideRight
                                        maximumLineCount: 2
                                        wrapMode: Text.Wrap
                                    }

                                    // Close button (×)
                                    Rectangle {
                                        Layout.preferredWidth: 22
                                        Layout.preferredHeight: 22
                                        Layout.alignment: Qt.AlignTop
                                        radius: 11
                                        color: closeMouse.containsMouse ? Services.ShellConfig.accentWithAlpha(0.1412) : "transparent"

                                        Behavior on color {
                                            ColorAnimation { duration: 120 }
                                        }

                                        Text {
                                            anchors.centerIn: parent
                                            text: "×"
                                            color: closeMouse.containsMouse
                                                ? Services.ShellConfig.textPrimary
                                                : Services.ShellConfig.textSecondary
                                            font.family: root.fontFamily
                                            font.pixelSize: 15
                                            font.weight: Font.Medium
                                        }

                                        MouseArea {
                                            id: closeMouse
                                            anchors.fill: parent
                                            hoverEnabled: true
                                            cursorShape: Qt.PointingHandCursor
                                            onClicked: root.service.dismissPopup(cardSlot.modelData.uid)
                                        }
                                    }
                                }

                                Text {
                                    Layout.fillWidth: true
                                    visible: text.length > 0
                                    text: cardSlot.modelData.body
                                    color: root.bodyColor
                                    font.family: root.fontFamily
                                    font.pixelSize: 12
                                    textFormat: Text.StyledText
                                    wrapMode: Text.Wrap
                                    maximumLineCount: 4
                                    elide: Text.ElideRight
                                }
                            }
                        }

                        // Action buttons (if notification includes actions)
                        Flow {
                            Layout.fillWidth: true
                            Layout.leftMargin: 47
                            visible: cardSlot.modelData.actions && cardSlot.modelData.actions.length > 0
                            spacing: 6

                            Repeater {
                                model: cardSlot.modelData.actions || []

                                delegate: Rectangle {
                                    id: actionBtn
                                    required property var modelData
                                    height: 24
                                    width: actionLabel.implicitWidth + 18
                                    radius: 10
                                    color: actionMouse.containsMouse ? Services.ShellConfig.accentWithAlpha(0.1961) : Services.ShellConfig.accentWithAlpha(0.0941)
                                    border.width: 1
                                    border.color: actionMouse.containsMouse ? root.accentColor : Services.ShellConfig.accentWithAlpha(0.2667)

                                    Behavior on color { ColorAnimation { duration: 120 } }
                                    Behavior on border.color { ColorAnimation { duration: 120 } }

                                    Text {
                                        id: actionLabel
                                        anchors.centerIn: parent
                                        text: actionBtn.modelData.text
                                        color: Services.ShellConfig.textPrimary
                                        font.family: root.fontFamily
                                        font.pixelSize: 11
                                        font.weight: Font.Medium
                                    }

                                    MouseArea {
                                        id: actionMouse
                                        anchors.fill: parent
                                        hoverEnabled: true
                                        cursorShape: Qt.PointingHandCursor
                                        onClicked: root.service.invokeAction(
                                            cardSlot.modelData.uid,
                                            actionBtn.modelData
                                        )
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
