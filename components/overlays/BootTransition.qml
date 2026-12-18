import QtQuick
import Quickshell
import Quickshell.Wayland
import "../../services" as Services

PanelWindow {
    id: root

    signal started()
    signal finished()
    property bool completed: false
    property bool animationEnabled: true

    anchors {
        top: true
        bottom: true
        left: true
        right: true
    }
    color: "transparent"
    exclusionMode: ExclusionMode.Ignore
    visible: root.animationEnabled && !root.completed

    WlrLayershell.namespace: "shell-propio-boot-transition"
    WlrLayershell.layer: WlrLayer.Overlay
    WlrLayershell.keyboardFocus: WlrKeyboardFocus.None

    mask: Region {}

    Component.onCompleted: {
        root.started();
        if (!root.animationEnabled) {
            root.completed = true;
            root.finished();
            return;
        }
        emblemAnimation.start();
        curtainAnimation.start();
        finishTimer.start();
    }

    Rectangle {
        id: curtain
        anchors.fill: parent
        color: Services.ShellConfig.bgPrimary
        opacity: 1
    }

    Item {
        id: emblem
        width: 76
        height: 76
        anchors.centerIn: parent
        scale: 0.85
        opacity: 1

        Rectangle {
            anchors.fill: parent
            radius: width / 2
            color: Services.ShellConfig.bgPrimary
            border.width: 1
            border.color: Services.ShellConfig.accentColor
            opacity: 0.8
        }

        Rectangle {
            width: 46
            height: 46
            radius: 23
            anchors.centerIn: parent
            color: Services.ShellConfig.bgCard
            border.width: 1
            border.color: Services.ShellConfig.borderMuted

            Text {
                anchors.centerIn: parent
                text: String.fromCodePoint(0xf32e)
                color: Services.ShellConfig.accentColor
                font.family: "Symbols Nerd Font"
                font.pixelSize: 24
            }
        }

    }

    NumberAnimation {
        id: emblemAnimation
        target: emblem
        property: "scale"
        from: 0.85
        to: 1
        duration: Services.ShellConfig.animationDuration(280)
        easing.type: Easing.OutCubic
    }

    NumberAnimation {
        id: curtainAnimation
        target: curtain
        property: "opacity"
        from: 1
        to: 0
        duration: Services.ShellConfig.animationDuration(450)
        easing.type: Easing.OutCubic
    }

    Timer {
        id: finishTimer
        interval: Math.max(1, Services.ShellConfig.animationDuration(650))
        repeat: false
        onTriggered: {
            root.completed = true;
            root.finished();
        }
    }
}
