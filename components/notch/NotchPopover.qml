import QtQuick
import Quickshell
import "../../services" as Services

PopupWindow {
    id: root

    property bool open: false
    property var parentWindow: null
    property Item anchorItem: null
    property bool isBottom: false
    property string expansionOrigin: "anchorCorner"
    property int panelWidth: 320
    property int panelHeight: 300
    property int curveRadius: 20
    property int openDuration: 240
    property int closeDuration: 190
    property color fillColor: Services.ShellConfig.bgPrimary

    default property alias contentData: contentRoot.data

    signal closeRequested()

    property bool _animatingOut: false
    readonly property bool _canShow: root.parentWindow !== null && root.anchorItem !== null
    readonly property real _startW: root.anchorItem ? Math.max(34, root.anchorItem.width) : 36
    readonly property real _startH: root.anchorItem ? Math.max(28, root.anchorItem.height) : 28

    visible: (root.open || root._animatingOut) && root._canShow
    color: "transparent"
    grabFocus: false
    onClosed: {
        root._animatingOut = false;
        if (root.open)
            root.closeRequested();
    }

    Shortcut {
        sequence: "Escape"
        enabled: root.open
        context: Qt.ApplicationShortcut
        onActivated: root.closeRequested()
    }

    mask: Region {
        Region {
            item: morphCard
            radius: morphCard.radius
        }
    }

    anchor.window: root.parentWindow
    anchor.item: root.anchorItem
    anchor.edges: (root.isBottom ? Edges.Top : Edges.Bottom) | Edges.Right
    anchor.gravity: (root.isBottom ? Edges.Top : Edges.Bottom) | Edges.Left
    anchor.adjustment: PopupAdjustment.Slide
    anchor.margins.top: root.isBottom ? 0 : 4
    anchor.margins.bottom: root.isBottom ? 4 : 0

    implicitWidth: root.panelWidth + 16
    implicitHeight: root.panelHeight + 16

    function retargetOpenAnimation() {
        if (!root.open || closeAnim.running)
            return;
        if (openAnim.running)
            openAnim.restart();
        else
            resizeAnim.restart();
    }

    onPanelWidthChanged: root.retargetOpenAnimation()
    onPanelHeightChanged: root.retargetOpenAnimation()

    onOpenChanged: {
        if (root.open) {
            const reversingClose = root._animatingOut;
            root._animatingOut = false;
            closeAnim.stop();
            resizeAnim.stop();
            if (root._canShow) {
                if (!reversingClose) {
                    morphCard.width = root._startW;
                    morphCard.height = root._startH;
                    morphCard.radius = 14;
                    morphCard.opacity = 0.45;
                    contentRoot.opacity = 0.0;
                }
                openAnim.restart();
                keyScope.forceActiveFocus();
            }
        } else if (visible) {
            openAnim.stop();
            resizeAnim.stop();
            root._animatingOut = true;
            closeAnim.restart();
        }
    }

    ParallelAnimation {
        id: openAnim
        NumberAnimation {
            target: morphCard
            property: "width"
            to: root.panelWidth
            duration: Math.max(1,
                Services.ShellConfig.animationDuration(root.openDuration))
            easing.type: Easing.OutCubic
        }
        NumberAnimation {
            target: morphCard
            property: "height"
            to: root.panelHeight
            duration: Math.max(1,
                Services.ShellConfig.animationDuration(root.openDuration + 20))
            easing.type: Easing.OutCubic
        }
        NumberAnimation {
            target: morphCard
            property: "radius"
            to: root.curveRadius
            duration: Math.max(1,
                Services.ShellConfig.animationDuration(root.openDuration - 20))
            easing.type: Easing.OutCubic
        }
        NumberAnimation {
            target: morphCard
            property: "opacity"
            to: 1.0
            duration: Math.max(1, Services.ShellConfig.animationDuration(140))
            easing.type: Easing.OutQuad
        }
        SequentialAnimation {
            PauseAnimation { duration: Math.max(0, Services.ShellConfig.animationDuration(70)) }
            NumberAnimation {
                target: contentRoot
                property: "opacity"
                to: 1.0
                duration: Math.max(1, Services.ShellConfig.animationDuration(160))
                easing.type: Easing.OutQuad
            }
        }
    }

    ParallelAnimation {
        id: resizeAnim
        NumberAnimation {
            target: morphCard
            property: "width"
            to: root.panelWidth
            duration: Math.max(1, Services.ShellConfig.animationDuration(150))
            easing.type: Easing.OutCubic
        }
        NumberAnimation {
            target: morphCard
            property: "height"
            to: root.panelHeight
            duration: Math.max(1, Services.ShellConfig.animationDuration(150))
            easing.type: Easing.OutCubic
        }
    }

    SequentialAnimation {
        id: closeAnim
        ParallelAnimation {
            NumberAnimation {
                target: contentRoot
                property: "opacity"
                to: 0.0
                duration: Math.max(1, Services.ShellConfig.animationDuration(90))
                easing.type: Easing.InQuad
            }
            NumberAnimation {
                target: morphCard
                property: "width"
                to: root._startW
                duration: Math.max(1,
                    Services.ShellConfig.animationDuration(root.closeDuration))
                easing.type: Easing.InCubic
            }
            NumberAnimation {
                target: morphCard
                property: "height"
                to: root._startH
                duration: Math.max(1,
                    Services.ShellConfig.animationDuration(root.closeDuration))
                easing.type: Easing.InCubic
            }
            NumberAnimation {
                target: morphCard
                property: "radius"
                to: 14
                duration: Math.max(1,
                    Services.ShellConfig.animationDuration(root.closeDuration))
                easing.type: Easing.InCubic
            }
            NumberAnimation {
                target: morphCard
                property: "opacity"
                to: 0.0
                duration: Math.max(1, Services.ShellConfig.animationDuration(160))
                easing.type: Easing.InQuad
            }
        }
        ScriptAction {
            script: root._animatingOut = false
        }
    }

    Item {
        id: keyScope
        anchors.fill: parent
        focus: true
        Keys.onEscapePressed: root.closeRequested()

        Rectangle {
            id: shadowHalo
            anchors.fill: morphCard
            anchors.margins: -3
            radius: morphCard.radius + 3
            color: "transparent"
            border.width: 3
            border.color: "#38000000"
            opacity: morphCard.opacity
        }

        Rectangle {
            id: morphCard
            anchors.right: parent.right
            anchors.rightMargin: root.expansionOrigin === "anchorCorner" ? 8 : 0
            anchors.horizontalCenter: root.expansionOrigin === "anchorCenter"
                ? parent.horizontalCenter : undefined
            anchors.top: root.isBottom ? undefined : parent.top
            anchors.topMargin: root.isBottom ? 0 : 4
            anchors.bottom: root.isBottom ? parent.bottom : undefined
            anchors.bottomMargin: root.isBottom ? 4 : 0

            width: root.panelWidth
            height: root.panelHeight
            radius: root.curveRadius
            color: root.fillColor
            border.width: 1
            border.color: Services.ShellConfig.borderSubtle
            clip: true

            Item {
                id: contentRoot
                width: Math.max(0, morphCard.width - 28)
                height: Math.max(0, morphCard.height - 28)
                anchors.top: parent.top
                anchors.right: parent.right
                anchors.topMargin: 14
                anchors.rightMargin: 14
            }
        }
    }
}
