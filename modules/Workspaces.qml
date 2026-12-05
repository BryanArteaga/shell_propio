import QtQuick
import QtQuick.Effects
import QtQuick.Layouts
import Quickshell
import Quickshell.Io
import "../services" as Services

Item {
    id: root

    property string outputName: ""
    property color surfaceColor: Services.ShellConfig.bgPrimary
    property color activeColor: Services.ShellConfig.accentColor
    property color inactiveColor: Services.ShellConfig.accentMuted
    property color hoverColor: Services.ShellConfig.textSecondary
    property color urgentColor: "#f38ba8"

    property var workspaces: []
    property real activePulseScale: 1
    property bool workspaceStateInitialized: false
    readonly property int activeWorkspaceId: {
        const active = root.workspaces.find(w => w.is_focused || w.is_active);
        return active ? active.id : -1;
    }

    implicitHeight: 28
    implicitWidth: Math.max(44, wsRow.implicitWidth + 20)
    height: implicitHeight
    width: implicitWidth

    onActiveWorkspaceIdChanged: {
        if (root.activeWorkspaceId < 0)
            return;
        if (!root.workspaceStateInitialized) {
            root.workspaceStateInitialized = true;
            return;
        }
        root.activePulseScale = 1.24;
        activePulseAnimation.restart();
    }

    NumberAnimation {
        id: activePulseAnimation
        target: root
        property: "activePulseScale"
        from: 1.24
        to: 1
        duration: 240
        easing.type: Easing.OutBack
    }

    function updateFilteredWorkspaces(list) {
        const sorted = list.slice().sort((a, b) => a.idx - b.idx);
        if (root.outputName !== "") {
            const onOutput = sorted.filter(w => w.output === root.outputName);
            if (onOutput.length > 0) {
                root.workspaces = onOutput;
                return;
            }
        }
        root.workspaces = sorted;
    }

    function handleStreamLine(line) {
        const trimmed = line.trim();
        if (!trimmed)
            return;

        try {
            const ev = JSON.parse(trimmed);
            if (ev.WorkspacesChanged && ev.WorkspacesChanged.workspaces) {
                updateFilteredWorkspaces(ev.WorkspacesChanged.workspaces);
            } else if (ev.WorkspaceActivated) {
                const activatedId = ev.WorkspaceActivated.id;
                const focused = ev.WorkspaceActivated.focused === true;
                let targetOutput = "";
                for (let i = 0; i < root.workspaces.length; i++) {
                    if (root.workspaces[i].id === activatedId) {
                        targetOutput = root.workspaces[i].output || "";
                        break;
                    }
                }
                if (targetOutput === "" && root.workspaces.length > 0) {
                    // Refresh full list if workspace id wasn't in our filtered view yet
                    initialQuery.running = true;
                    return;
                }
                const updated = root.workspaces.map(w => {
                    const copy = Object.assign({}, w);
                    if (copy.output === targetOutput) {
                        copy.is_active = (copy.id === activatedId);
                    }
                    if (focused) {
                        copy.is_focused = (copy.id === activatedId);
                    }
                    return copy;
                });
                root.workspaces = updated;
            } else if (ev.WorkspaceUrgencyChanged) {
                const uid = ev.WorkspaceUrgencyChanged.id;
                const urgent = ev.WorkspaceUrgencyChanged.urgent === true;
                root.workspaces = root.workspaces.map(w => {
                    if (w.id !== uid)
                        return w;
                    const copy = Object.assign({}, w);
                    copy.is_urgent = urgent;
                    return copy;
                });
            }
        } catch (e) {
            // Ignore malformed or partial JSON lines
        }
    }

    Process {
        id: initialQuery
        command: ["niri", "msg", "-j", "workspaces"]
        running: true
        stdout: StdioCollector {
            onStreamFinished: {
                try {
                    const data = JSON.parse(text);
                    if (Array.isArray(data)) {
                        root.updateFilteredWorkspaces(data);
                    }
                } catch (e) {
                    console.warn("Workspaces: failed to parse initial query:", e);
                }
            }
        }
    }

    Process {
        id: eventStream
        command: ["niri", "msg", "-j", "event-stream"]
        running: true
        stdout: SplitParser {
            onRead: line => root.handleStreamLine(line)
        }
        onExited: (code, status) => {
            reconnectTimer.restart();
        }
    }

    Timer {
        id: reconnectTimer
        interval: 1500
        repeat: false
        onTriggered: {
            initialQuery.running = true;
            eventStream.running = true;
        }
    }

    Rectangle {
        id: pillBg
        anchors.fill: parent
        radius: height / 2
        color: root.surfaceColor
        visible: false
        layer.enabled: true
    }

    MultiEffect {
        anchors.fill: pillBg
        source: pillBg
        autoPaddingEnabled: true
        shadowEnabled: true
        shadowColor: "#80000000"
        shadowBlur: 0.45
        shadowVerticalOffset: 3
        shadowHorizontalOffset: 0
    }

    MouseArea {
        anchors.fill: parent
        acceptedButtons: Qt.NoButton
        hoverEnabled: true
        onWheel: wheel => {
            const delta = wheel.angleDelta.y !== 0
                ? wheel.angleDelta.y : wheel.pixelDelta.y;
            if (delta > 0) {
                Quickshell.execDetached(["niri", "msg", "action", "focus-workspace-up"]);
            } else if (delta < 0) {
                Quickshell.execDetached(["niri", "msg", "action", "focus-workspace-down"]);
            }
            wheel.accepted = delta !== 0;
        }
    }

    Row {
        id: wsRow
        anchors.centerIn: parent
        spacing: 6

        Repeater {
            model: root.workspaces

            delegate: Item {
                id: wsItem
                required property var modelData
                readonly property bool isActive: modelData.is_active || modelData.is_focused
                readonly property bool isUrgent: modelData.is_urgent === true

                width: isActive ? 24 : 8
                height: 16

                Behavior on width {
                    NumberAnimation {
                        duration: 180
                        easing.type: Easing.OutCubic
                    }
                }

                Rectangle {
                    anchors.centerIn: parent
                    width: parent.width
                    height: 8
                    radius: 4
                    scale: wsItem.isActive ? root.activePulseScale : 1
                    color: {
                        if (wsItem.isActive)
                            return root.activeColor;
                        if (wsItem.isUrgent)
                            return root.urgentColor;
                        if (wsMouse.containsMouse)
                            return root.hoverColor;
                        return root.inactiveColor;
                    }

                    Behavior on color {
                        ColorAnimation {
                            duration: 150
                        }
                    }
                }

                MouseArea {
                    id: wsMouse
                    anchors.fill: parent
                    hoverEnabled: true
                    cursorShape: Qt.PointingHandCursor
                    onClicked: {
                        Quickshell.execDetached([
                            "niri", "msg", "action", "focus-workspace", String(wsItem.modelData.idx)
                        ]);
                    }
                }
            }
        }
    }
}
