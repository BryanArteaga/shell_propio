import QtQuick
import Quickshell
import Quickshell.Io

Scope {
    id: root
    required property var shell
    required property var daemonService
    property bool pendingRefresh: false

    function updateNiriWindowCount(payload) {
        try {
            const windows = JSON.parse(payload);
            if (!Array.isArray(windows))
                throw new Error("expected a windows array");
            root.shell.niriWindows = windows;
            root.shell.openWindowCount = windows.length;
            root.shell.windowsReady = true;
            root.shell.windowListReady = root.shell.windowsReady
                && root.shell.workspacesReady;
        } catch (error) {
            console.warn("Bar: could not read Niri window list:", error);
        }
    }

    function updateNiriWorkspaces(payload) {
        try {
            const workspaces = JSON.parse(payload);
            if (!Array.isArray(workspaces))
                throw new Error("expected a workspaces array");
            root.shell.niriWorkspaces = workspaces;
            root.shell.workspacesReady = true;
            root.shell.windowListReady = root.shell.windowsReady
                && root.shell.workspacesReady;
        } catch (error) {
            console.warn("Bar: could not read Niri workspace list:", error);
        }
    }

    function refreshNiriState() {
        if (initialWindowsQuery.running || initialWorkspacesQuery.running) {
            root.pendingRefresh = true;
            return;
        }
        root.pendingRefresh = false;
        initialWindowsQuery.running = true;
        initialWorkspacesQuery.running = true;
    }

    function processNiriEvent(event) {
        if (event.WindowsChanged && Array.isArray(event.WindowsChanged.windows)) {
            root.updateNiriWindowCount(JSON.stringify(event.WindowsChanged.windows));
        } else if (event.WorkspacesChanged
                && Array.isArray(event.WorkspacesChanged.workspaces)) {
            root.updateNiriWorkspaces(
                JSON.stringify(event.WorkspacesChanged.workspaces));
        } else if (event.WorkspaceActivated) {
            const activeId = event.WorkspaceActivated.id;
            const isFocused = event.WorkspaceActivated.focused === true;
            let output = "";
            for (let i = 0; i < root.shell.niriWorkspaces.length; i++) {
                if (root.shell.niriWorkspaces[i].id === activeId) {
                    output = root.shell.niriWorkspaces[i].output || "";
                    break;
                }
            }
            if (output === "" && root.shell.niriWorkspaces.length > 0) {
                root.refreshNiriState();
                return;
            }
            root.shell.niriWorkspaces = root.shell.niriWorkspaces.map(workspace => {
                const copy = Object.assign({}, workspace);
                if (copy.output === output)
                    copy.is_active = copy.id === activeId;
                if (isFocused)
                    copy.is_focused = copy.id === activeId;
                return copy;
            });
        } else if (event.OverviewOpenedOrClosed) {
            root.shell.overviewOpen = Boolean(event.OverviewOpenedOrClosed.is_open);
        } else if (event.WindowOpenedOrChanged || event.WindowClosed) {
            root.refreshNiriState();
        }
    }

    Process {
        id: initialWindowsQuery
        command: ["niri", "msg", "--json", "windows"]
        running: !root.daemonService.connected
        stdout: StdioCollector {
            onStreamFinished: root.updateNiriWindowCount(text)
        }
        onExited: (exitCode, exitStatus) => {
            if (exitCode !== 0)
                console.warn("Bar: Niri window query failed with exit code", exitCode);
            if (root.pendingRefresh && !initialWorkspacesQuery.running)
                root.refreshNiriState();
        }
    }

    Process {
        id: initialWorkspacesQuery
        command: ["niri", "msg", "--json", "workspaces"]
        running: !root.daemonService.connected
        stdout: StdioCollector {
            onStreamFinished: root.updateNiriWorkspaces(text)
        }
        onExited: (exitCode, exitStatus) => {
            if (exitCode !== 0)
                console.warn("Bar: Niri workspace query failed with exit code", exitCode);
            if (root.pendingRefresh && !initialWindowsQuery.running)
                root.refreshNiriState();
        }
    }

    Process {
        id: niriWindowEvents
        command: ["niri", "msg", "--json", "event-stream"]
        running: !root.daemonService.connected
        stdout: SplitParser {
            onRead: line => {
                try {
                    root.processNiriEvent(JSON.parse(line));
                } catch (error) {
                    console.warn("Bar: could not parse Niri window event:", error);
                }
            }
        }
        onExited: (exitCode, exitStatus) => {
            if (exitCode !== 0)
                console.warn("Bar: Niri window event stream exited with code", exitCode);
            windowEventReconnect.restart();
        }
    }

    Timer {
        id: windowEventReconnect
        interval: 1500
        repeat: false
        onTriggered: {
            if (!root.daemonService.connected) {
                root.refreshNiriState();
                niriWindowEvents.running = true;
            }
        }
    }

    Connections {
        target: root.daemonService

        function onNiriWorkspacesUpdated(workspaces) {
            root.shell.niriWorkspaces = workspaces;
            root.shell.workspacesReady = true;
            root.shell.windowListReady = root.shell.windowsReady
                && root.shell.workspacesReady;
        }

        function onNiriWindowsUpdated(windows) {
            root.shell.niriWindows = windows;
            root.shell.windowsReady = true;
            root.shell.windowListReady = root.shell.windowsReady
                && root.shell.workspacesReady;
        }

        function onOverviewOpenChanged() {
            root.shell.overviewOpen = root.daemonService.overviewOpen;
        }

        function onConnectedChanged() {
            if (root.daemonService.connected) {
                if (root.daemonService.workspacesReady) {
                    root.shell.niriWorkspaces = root.daemonService.niriWorkspaces;
                    root.shell.workspacesReady = true;
                }
                if (root.daemonService.windowsReady) {
                    root.shell.niriWindows = root.daemonService.niriWindows;
                    root.shell.windowsReady = true;
                }
                root.shell.windowListReady = root.shell.windowsReady
                    && root.shell.workspacesReady;
                root.shell.overviewOpen = root.daemonService.overviewOpen;
            } else {
                root.refreshNiriState();
            }
        }
    }
}
