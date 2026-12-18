import QtQuick
import QtQuick.Layouts
import Quickshell
import ".." as Components
import "../../services" as Services

Item {
    id: root

    property bool open: false
    property var parentWindow: null
    property Item anchorItem: null
    property var menu: null
    property string title: ""
    property bool isBottom: false
    property bool anchorHovered: false
    property var menuStack: []
    readonly property int entryCount: menuOpener.children.values.length
    readonly property int desiredPanelWidth: {
        const entries = menuOpener.children.values;
        const title = menuStack.length > 0
            ? String(menuStack[menuStack.length - 1].text || root.title)
            : (root.title.length > 0 ? root.title : "Opciones");
        let contentWidth = headerMetrics.advanceWidth(title)
            + (menuStack.length > 0 ? 24 : 0);
        for (let i = 0; i < entries.length; i++) {
            if (entries[i].isSeparator)
                continue;
            const rowWidth = rowMetrics.advanceWidth(String(entries[i].text || ""))
                + 66 + (entries[i].hasChildren ? 22 : 0);
            contentWidth = Math.max(contentWidth, rowWidth);
        }
        return Math.min(320, Math.max(192, Math.ceil(contentWidth + 28)));
    }
    readonly property int desiredPanelHeight: {
        const entries = menuOpener.children.values;
        let height = 65;
        for (let i = 0; i < entries.length; i++) {
            height += entries[i].isSeparator ? 7 : 28;
            if (i < entries.length - 1)
                height += 1;
        }
        return Math.min(300, Math.max(96, height));
    }
    readonly property var activeMenu: menuStack.length > 0
        ? menuStack[menuStack.length - 1] : menu

    signal closeRequested()
    signal menuOpened()
    signal menuClosed()

    function close() {
        root.open = false;
        root.menuStack = [];
    }

    onOpenChanged: {
        if (root.open) {
            root.menuStack = [];
            root.menuOpened();
            if (!root.anchorHovered && !popupHover.hovered)
                dismissTimer.restart();
        } else {
            dismissTimer.stop();
            root.menuClosed();
        }
    }

    onAnchorHoveredChanged: {
        if (root.anchorHovered)
            dismissTimer.stop();
        else if (root.open)
            dismissTimer.restart();
    }

    Timer {
        id: dismissTimer
        interval: 250
        repeat: false
        onTriggered: {
            if (root.open && !root.anchorHovered && !popupHover.hovered)
                root.closeRequested();
        }
    }

    FontMetrics {
        id: rowMetrics
        font.family: "Red Hat Text"
        font.pixelSize: 11
    }

    FontMetrics {
        id: headerMetrics
        font.family: "Red Hat Text"
        font.pixelSize: 12
        font.weight: Font.DemiBold
    }

    QsMenuOpener {
        id: menuOpener
        menu: root.activeMenu
    }

    Components.NotchPopover {
        id: popup
        open: root.open
        parentWindow: root.parentWindow
        anchorItem: root.anchorItem
        isBottom: root.isBottom
        panelWidth: root.desiredPanelWidth
        panelHeight: root.desiredPanelHeight
        onCloseRequested: root.closeRequested()

        ColumnLayout {
            anchors.fill: parent
            spacing: 6

            RowLayout {
                Layout.fillWidth: true
                Layout.preferredHeight: 24
                spacing: 6

                Text {
                    visible: root.menuStack.length > 0
                    text: "\u2190"
                    color: Services.ShellConfig.accentColor
                    font.pixelSize: 16
                    Layout.preferredWidth: 18
                    horizontalAlignment: Text.AlignHCenter
                    verticalAlignment: Text.AlignVCenter

                    MouseArea {
                        anchors.fill: parent
                        cursorShape: Qt.PointingHandCursor
                        onClicked: root.menuStack = root.menuStack.slice(0, -1)
                    }
                }

                Text {
                    Layout.fillWidth: true
                    text: root.menuStack.length > 0
                        ? String(root.menuStack[root.menuStack.length - 1].text || root.title)
                        : (root.title.length > 0 ? root.title : "Opciones")
                    color: Services.ShellConfig.textPrimary
                    font.family: "Red Hat Text"
                    font.pixelSize: 12
                    font.weight: Font.DemiBold
                    elide: Text.ElideRight
                    verticalAlignment: Text.AlignVCenter
                }
            }

            Rectangle {
                Layout.fillWidth: true
                Layout.preferredHeight: 1
                color: Services.ShellConfig.borderSubtle
            }

            ListView {
                id: menuList
                Layout.fillWidth: true
                Layout.fillHeight: true
                clip: true
                spacing: 1
                boundsBehavior: Flickable.StopAtBounds
                model: menuOpener.children

                delegate: Item {
                    id: menuRow
                    required property var modelData
                    width: menuList.width
                    height: modelData.isSeparator ? 7 : 28

                    Rectangle {
                        visible: menuRow.modelData.isSeparator
                        anchors.left: parent.left
                        anchors.right: parent.right
                        anchors.verticalCenter: parent.verticalCenter
                        height: 1
                        color: Services.ShellConfig.borderSubtle
                    }

                    Rectangle {
                        visible: !menuRow.modelData.isSeparator
                        anchors.fill: parent
                        radius: 8
                        color: menuHover.containsMouse
                            ? Services.ShellConfig.bgHover : "transparent"
                    }

                    RowLayout {
                        visible: !menuRow.modelData.isSeparator
                        anchors.fill: parent
                        anchors.leftMargin: 8
                        anchors.rightMargin: 8
                        spacing: 8

                        Item {
                            Layout.preferredWidth: 18
                            Layout.preferredHeight: 18

                            Image {
                                anchors.fill: parent
                                source: menuRow.modelData.icon
                                sourceSize: Qt.size(
                                    Math.ceil(width * Screen.devicePixelRatio * 2),
                                    Math.ceil(height * Screen.devicePixelRatio * 2))
                                fillMode: Image.PreserveAspectFit
                                smooth: true
                                mipmap: true
                                asynchronous: true
                                visible: source !== ""
                            }
                        }

                        Text {
                            Layout.preferredWidth: 16
                            visible: menuRow.modelData.buttonType !== QsMenuButtonType.None
                            text: menuRow.modelData.checkState === Qt.Checked ? "\u2713"
                                : (menuRow.modelData.checkState === Qt.PartiallyChecked
                                    ? "\u2212" : "")
                            color: Services.ShellConfig.accentColor
                            font.pixelSize: 12
                            horizontalAlignment: Text.AlignHCenter
                            verticalAlignment: Text.AlignVCenter
                        }

                        Text {
                            Layout.fillWidth: true
                            text: menuRow.modelData.text
                            color: menuRow.modelData.enabled
                                ? Services.ShellConfig.textPrimary
                                : Services.ShellConfig.textSecondary
                            font.family: "Red Hat Text"
                            font.pixelSize: 11
                            elide: Text.ElideRight
                            verticalAlignment: Text.AlignVCenter
                        }

                        Text {
                            visible: menuRow.modelData.hasChildren
                            text: "\u203a"
                            color: Services.ShellConfig.textSecondary
                            font.pixelSize: 18
                            verticalAlignment: Text.AlignVCenter
                        }
                    }

                    HoverHandler {
                        id: menuHover
                        enabled: !menuRow.modelData.isSeparator
                    }

                    MouseArea {
                        anchors.fill: parent
                        enabled: !menuRow.modelData.isSeparator && menuRow.modelData.enabled
                        cursorShape: Qt.PointingHandCursor
                        onClicked: {
                            if (menuRow.modelData.hasChildren) {
                                root.menuStack = root.menuStack.concat([menuRow.modelData]);
                            } else {
                                menuRow.modelData.triggered();
                                root.closeRequested();
                            }
                        }
                    }
                }

                HoverHandler {
                    id: popupHover
                    onHoveredChanged: {
                        if (hovered)
                            dismissTimer.stop();
                        else if (root.open)
                            dismissTimer.restart();
                    }
                }
            }
        }
    }
}
