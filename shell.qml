//@ pragma UseQApplication
import QtQuick
import QtQuick.Effects
import QtQuick.Layouts
import Quickshell
import Quickshell.Io
import Quickshell.Networking
import Quickshell.Services.SystemTray as Sni
import Quickshell.Wayland

import "components"
import "modules"
import "services" as Services

ShellRoot {
    id: root

    property string activeOverlay: ""
    property int popoverCloseRequest: 0
    property int launcherToggleRequest: 0
    property string launcherTargetScreen: ""
    property bool desktopWidgetsEditMode: false
    property int openWindowCount: 0
    property var niriWindows: []
    property var niriWorkspaces: []
    property bool windowsReady: false
    property bool workspacesReady: false
    property bool windowListReady: false
    property bool overviewOpen: false
    property bool bootStarted: false
    property bool shuttingDown: false
    property string shutdownMessage: ""
    property int shutdownIcon: 0
    property var shutdownCommand: []
    property var systemTrayRef: null
    readonly property var wallpaperServiceRef: wallpaperService
    readonly property var shellConfig: Services.ShellConfig
    readonly property var depthServiceRef: desktopDepthService
    readonly property var systemMetricsRef: systemMetrics

    function toggleOverlay(name) {
        root.activeOverlay = root.activeOverlay === name ? "" : name;
    }

    function adjustVolumePercent(delta) {
        const limit = Number(root.shellConfig.getSetting("volumeLimit"));
        if (daemonService.sendCommand({ cmd: "adjust_volume", delta: delta, limit: limit }))
            return;
        if (root.systemTrayRef) {
            root.systemTrayRef.adjustVolume(delta / 100);
            return;
        }
        console.warn("Shell IPC: audio controls are not ready");
    }

    function toggleSystemMute(microphone) {
        const command = microphone ? "toggle_mic_mute" : "toggle_mute";
        if (daemonService.sendCommand({ cmd: command }))
            return;
        if (root.systemTrayRef) {
            if (microphone)
                root.systemTrayRef.toggleMicMute();
            else
                root.systemTrayRef.toggleMute();
            return;
        }
        console.warn("Shell IPC: audio controls are not ready");
    }

    function adjustBrightnessPercent(delta) {
        if (root.systemTrayRef) {
            root.systemTrayRef.adjustBrightness(delta);
            return;
        }
        console.warn("Shell IPC: brightness controls are not ready");
    }

    function requestLauncher(screenName) {
        root.launcherTargetScreen = screenName;
        root.launcherToggleRequest++;
    }

    function updateNiriWindowCount(payload) {
        try {
            const windows = JSON.parse(payload);
            if (!Array.isArray(windows))
                throw new Error("expected a windows array");
            root.niriWindows = windows;
            root.openWindowCount = windows.length;
            root.windowsReady = true;
            root.windowListReady = root.windowsReady && root.workspacesReady;
        } catch (error) {
            console.warn("Bar: could not read Niri window list:", error);
        }
    }

    function updateNiriWorkspaces(payload) {
        try {
            const workspaces = JSON.parse(payload);
            if (!Array.isArray(workspaces))
                throw new Error("expected a workspaces array");
            root.niriWorkspaces = workspaces;
            root.workspacesReady = true;
            root.windowListReady = root.windowsReady && root.workspacesReady;
        } catch (error) {
            console.warn("Bar: could not read Niri workspace list:", error);
        }
    }

    property bool pendingNiriRefresh: false

    function refreshNiriState() {
        if (initialWindowsQuery.running || initialWorkspacesQuery.running) {
            root.pendingNiriRefresh = true;
            return;
        }
        root.pendingNiriRefresh = false;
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
            const aid = event.WorkspaceActivated.id;
            const isFocused = event.WorkspaceActivated.focused === true;
            let out = "";
            for (let i = 0; i < root.niriWorkspaces.length; i++) {
                if (root.niriWorkspaces[i].id === aid) {
                    out = root.niriWorkspaces[i].output || "";
                    break;
                }
            }
            if (out === "" && root.niriWorkspaces.length > 0) {
                root.refreshNiriState();
                return;
            }
            root.niriWorkspaces = root.niriWorkspaces.map(w => {
                const c = Object.assign({}, w);
                if (c.output === out)
                    c.is_active = (c.id === aid);
                if (isFocused)
                    c.is_focused = (c.id === aid);
                return c;
            });
        } else if (event.OverviewOpenedOrClosed) {
            root.overviewOpen = Boolean(event.OverviewOpenedOrClosed.is_open);
        } else if (event.WindowOpenedOrChanged || event.WindowClosed) {
            root.refreshNiriState();
        }
    }

    readonly property var focusedWorkspace: root.niriWorkspaces.find(workspace =>
        workspace.is_focused) || null
    readonly property var focusedWsId: root.focusedWorkspace
        ? root.focusedWorkspace.id : null
    readonly property bool hasWindowsInActiveWs: root.focusedWsId !== null
        && root.niriWindows.some(window =>
            window.workspace_id === root.focusedWsId)

    function handleSettingsAction(action) {
        switch (action) {
        case "actionRescanWallpapers":
            wallpaperService.scan();
            break;
        case "actionTestSwitcher":
            root.activeOverlay = "wallpaper";
            break;
        case "actionClearMasks":
            desktopDepthService.clearCache();
            break;
        case "actionClearClipboard":
            clipboardService.wipe();
            break;
        case "actionClearNotifications":
            notificationService.clearHistory();
            break;
        case "actionTestLock":
            root.activeOverlay = "lockscreen";
            lockScreen.locked = true;
            break;
        case "hardwareWifi":
            Quickshell.execDetached([
                "nmcli", "radio", "wifi", Networking.wifiEnabled ? "off" : "on"
            ]);
            break;
        case "hardwareBluetooth":
            bluetoothService.toggle();
            break;
        case "actionReloadShell":
            Quickshell.execDetached([
                "sh", "-c",
                "sleep 0.4; kill -TERM \"$1\"; sleep 0.6; qs -p \"$2\"",
                "settings-reload",
                String(Quickshell.processId),
                "/home/brste/Project/shell_propio"
            ]);
            break;
        }
    }

    function beginShutdown(message, icon, command) {
        if (!root.shellConfig.getSetting("shutdownAnimationEnabled")
                || Services.ShellConfig.animationDuration(450) === 0) {
            Quickshell.execDetached(command);
            return;
        }
        root.shutdownMessage = message;
        root.shutdownIcon = icon;
        root.shutdownCommand = command;
        root.shuttingDown = true;
        shutdownTimer.restart();
    }

    IpcHandler {
        target: "settings"
        function toggle(): void {
            root.toggleOverlay("settings");
        }
    }

    IpcHandler {
        target: "apps"
        function toggle(): void {
            const primaryScreen = Quickshell.screens.length > 0
                ? Quickshell.screens[0].name : "";
            root.requestLauncher(primaryScreen);
        }
    }

    IpcHandler {
        target: "power"
        function toggle(): void {
            root.toggleOverlay("power");
        }
    }

    IpcHandler {
        target: "clipboard"
        function toggle(): void {
            root.toggleOverlay("clipboard");
        }
    }

    IpcHandler {
        target: "wallpaper"
        function toggle(): void {
            root.toggleOverlay("wallpaper");
        }
        function next(): void {
            wallpaperService.next();
        }
        function previous(): void {
            wallpaperService.prev();
        }
    }

    IpcHandler {
        target: "osd"
        function showCapsLock(enabled: bool): void {
            osdService.showCapsLock(enabled);
        }
        function showCamera(enabled: bool): void {
            osdService.showCamera(enabled);
        }
        function showTouchpad(enabled: bool): void {
            osdService.showTouchpad(enabled);
        }
        function toggleTouchpad(): void {
            osdService.toggleTouchpad();
        }
    }

    IpcHandler {
        target: "audio"
        function volumeUp(): void {
            root.adjustVolumePercent(5);
        }
        function volumeDown(): void {
            root.adjustVolumePercent(-5);
        }
        function mute(): void {
            root.toggleSystemMute(false);
        }
        function micMute(): void {
            root.toggleSystemMute(true);
        }
    }

    IpcHandler {
        target: "brightness"
        function up(): void {
            root.adjustBrightnessPercent(5);
        }
        function down(): void {
            root.adjustBrightnessPercent(-5);
        }
    }

    IpcHandler {
        target: "popovers"
        function close(): void {
            root.popoverCloseRequest++;
            if (root.systemTrayRef)
                root.systemTrayRef.closePopovers();
        }
    }

    Timer {
        id: shutdownTimer
        interval: Math.max(1, Services.ShellConfig.animationDuration(450))
        repeat: false
        onTriggered: {
            if (root.shutdownCommand.length > 0)
                Quickshell.execDetached(root.shutdownCommand);
        }
    }

    Process {
        id: initialWindowsQuery
        command: ["niri", "msg", "--json", "windows"]
        running: !daemonService.connected
        stdout: StdioCollector {
            onStreamFinished: root.updateNiriWindowCount(text)
        }
        onExited: (exitCode, exitStatus) => {
            if (exitCode !== 0)
                console.warn("Bar: Niri window query failed with exit code", exitCode);
            if (root.pendingNiriRefresh && !initialWorkspacesQuery.running)
                root.refreshNiriState();
        }
    }

    Process {
        id: initialWorkspacesQuery
        command: ["niri", "msg", "--json", "workspaces"]
        running: !daemonService.connected
        stdout: StdioCollector {
            onStreamFinished: root.updateNiriWorkspaces(text)
        }
        onExited: (exitCode, exitStatus) => {
            if (exitCode !== 0)
                console.warn("Bar: Niri workspace query failed with exit code", exitCode);
            if (root.pendingNiriRefresh && !initialWindowsQuery.running)
                root.refreshNiriState();
        }
    }

    Process {
        id: niriWindowEvents
        command: ["niri", "msg", "--json", "event-stream"]
        running: !daemonService.connected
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
            if (!daemonService.connected) {
                root.refreshNiriState();
                niriWindowEvents.running = true;
            }
        }
    }

    Services.NotificationService {
        id: notificationService
        defaultTimeoutMs: Number(root.shellConfig.getSetting("notificationTimeout")) * 1000
        popupPosition: String(root.shellConfig.getSetting("notificationPosition"))
        Component.onCompleted: dnd = Boolean(root.shellConfig.getSetting("notificationsDnd"))
        onDndChanged: {
            if (root.shellConfig.getSetting("notificationsDnd") !== dnd)
                root.shellConfig.setSetting("notificationsDnd", dnd);
        }
    }

    Services.DaemonService {
        id: daemonService
        onNiriWorkspacesUpdated: workspaces => {
            root.niriWorkspaces = workspaces;
            root.workspacesReady = true;
            root.windowListReady = root.windowsReady && root.workspacesReady;
        }
        onNiriWindowsUpdated: windows => {
            root.niriWindows = windows;
            root.windowsReady = true;
            root.windowListReady = root.windowsReady && root.workspacesReady;
        }
        onOverviewOpenChanged: root.overviewOpen = overviewOpen
        onConnectedChanged: {
            if (connected) {
                if (workspacesReady) {
                    root.niriWorkspaces = niriWorkspaces;
                    root.workspacesReady = true;
                }
                if (windowsReady) {
                    root.niriWindows = niriWindows;
                    root.windowsReady = true;
                }
                root.windowListReady = root.windowsReady && root.workspacesReady;
                root.overviewOpen = overviewOpen;
            } else {
                root.refreshNiriState();
            }
        }
    }

    Services.OsdService {
        id: osdService
        daemonService: daemonService
        enabled: Boolean(root.shellConfig.getSetting("osdEnabled"))
        timeoutMs: Number(root.shellConfig.getSetting("osdTimeout"))
        maxVolume: Number(root.shellConfig.getSetting("volumeLimit"))
    }

    Services.MediaService {
        id: mprisService
    }

    Services.SystemMetrics {
        id: systemMetrics
        daemonService: daemonService
        refreshInterval: Number(root.shellConfig.getSetting("systemMetricsInterval"))
    }

    Services.WeatherService {
        id: weatherService
        location: String(root.shellConfig.getSetting("weatherLocation"))
    }

    Services.BluetoothService {
        id: bluetoothService
    }

    Services.ClipboardService {
        id: clipboardService
        maxEntries: Number(root.shellConfig.getSetting("clipboardMaxEntries"))
        imageLabels: Boolean(root.shellConfig.getSetting("clipboardImageLabels"))
    }

    Services.WallpaperService {
        id: wallpaperService
        fitMode: root.shellConfig.wallpaperFitMode
        wallpaperDirectory: String(root.shellConfig.getSetting("wallpaperDirectory"))
        transitionDuration: Number(root.shellConfig.getSetting("transitionDuration"))
            === 0 ? 0 : Services.ShellConfig.animationDuration(
                Number(root.shellConfig.getSetting("transitionDuration")))
        transitionEffect: String(root.shellConfig.getSetting("transitionEffect"))
        autoRotate: Boolean(root.shellConfig.getSetting("autoRotateWallpapers"))
        autoRotateMinutes: Number(root.shellConfig.getSetting("autoRotateMinutes"))
    }

    Services.ThemeService {
        id: themeService
        shellConfig: root.shellConfig
        wallpaperService: wallpaperService
    }

    Services.DepthService {
        id: desktopDepthService
        enabled: root.shellConfig.widgetsStyle === "depth"
    }

    Process {
        id: idleProcess
        command: [
            "swayidle", "-w",
            "timeout", String(root.shellConfig.getSetting("lockTimeout")),
            "qs -p /home/brste/Project/shell_propio ipc call lockscreen lock",
            "timeout", String(root.shellConfig.getSetting("monitorOffTimeout")),
            "niri msg action power-off-monitors",
            "resume", "niri msg action power-on-monitors",
            "before-sleep", "qs -p /home/brste/Project/shell_propio ipc call lockscreen lock"
        ]
        running: true
        onExited: (code, status) => {
            if (code !== 0 && !root.restartingIdle)
                console.warn("IdleService: swayidle exited with code", code);
            if (!root.restartingIdle)
                idleRestartTimer.restart();
        }
    }

    property bool restartingIdle: false
    property string idleTimeoutSnapshot: String(root.shellConfig.getSetting("lockTimeout"))
        + ":" + String(root.shellConfig.getSetting("monitorOffTimeout"))

    Connections {
        target: root.shellConfig
        function onSettingsChanged() {
            const dnd = Boolean(root.shellConfig.getSetting("notificationsDnd"));
            if (notificationService.dnd !== dnd)
                notificationService.dnd = dnd;
            const snapshot = String(root.shellConfig.getSetting("lockTimeout"))
                + ":" + String(root.shellConfig.getSetting("monitorOffTimeout"));
            if (snapshot === root.idleTimeoutSnapshot)
                return;
            root.idleTimeoutSnapshot = snapshot;
            root.restartingIdle = true;
            idleProcess.running = false;
            idleRestartTimer.restart();
        }
    }

    Timer {
        id: idleRestartTimer
        interval: 250
        repeat: false
        onTriggered: {
            root.restartingIdle = false;
            idleProcess.running = true;
        }
    }

    IpcHandler {
        target: "widgets"
        function setStyle(style: string): void {
            root.shellConfig.setWidgetsStyle(style);
        }
        function edit(): void {
            root.activeOverlay = "";
            root.desktopWidgetsEditMode = true;
        }
    }

    Connections {
        target: root
        function onActiveOverlayChanged() {
            if (root.activeOverlay !== "")
                root.desktopWidgetsEditMode = false;
        }
    }

    IpcHandler {
        target: "theme"
        function setMode(mode: string): void {
            root.shellConfig.setThemeMode(mode);
        }
        function setProfile(profile: string): void {
            root.shellConfig.setSetting("colorSchemeMode", profile);
        }
    }

    IpcHandler {
        target: "media"
        function toggle(): void {
            const player = mprisService.activePlayer;
            if (player)
                player.togglePlaying();
        }
        function previous(): void {
            const player = mprisService.activePlayer;
            if (player && player.canGoPrevious)
                player.previous();
        }
        function next(): void {
            const player = mprisService.activePlayer;
            if (player && player.canGoNext)
                player.next();
        }
        function stop(): void {
            const player = mprisService.activePlayer;
            if (player)
                player.stop();
        }
    }

    AppLauncher {
        shellConfig: root.shellConfig
        active: root.activeOverlay === "apps-legacy"
        onToggleRequested: root.toggleOverlay("apps-legacy")
        onCloseRequested: root.activeOverlay = ""
        onSettingsRequested: root.toggleOverlay("settings")
    }

    SettingsWindow {
        shellConfig: root.shellConfig
        wallpaperService: wallpaperService
        systemTray: root.systemTrayRef
        bluetoothService: bluetoothService
        notificationService: notificationService
        clipboardService: clipboardService
        osdService: osdService
        active: root.activeOverlay === "settings"
        onToggleRequested: root.toggleOverlay("settings")
        onCloseRequested: root.activeOverlay = ""
        onActionRequested: action => root.handleSettingsAction(action)
        onWidgetEditorRequested: {
            root.activeOverlay = "";
            root.desktopWidgetsEditMode = true;
        }
    }

    ClipboardMenu {
        clipboardService: clipboardService
        active: root.activeOverlay === "clipboard"
        onToggleRequested: root.toggleOverlay("clipboard")
        onCloseRequested: root.activeOverlay = ""
    }

    WallpaperSwitcher {
        wallpaperService: wallpaperService
        shellConfig: root.shellConfig
        active: root.activeOverlay === "wallpaper"
        onToggleRequested: root.toggleOverlay("wallpaper")
        onCloseRequested: root.activeOverlay = ""
    }

    IpcHandler {
        target: "lockscreen"
        function lock(): void {
            root.activeOverlay = "lockscreen";
            lockScreen.locked = true;
        }
    }

    PowerMenu {
        active: root.activeOverlay === "power"
        onToggleRequested: root.toggleOverlay("power")
        onCloseRequested: root.activeOverlay = ""
        onShutdownRequested: (message, icon, command) =>
            root.beginShutdown(message, icon, command)
        onLockRequested: {
            root.activeOverlay = "lockscreen";
            lockScreen.locked = true;
        }
    }

    LockScreen {
        id: lockScreen
    }

    Connections {
        target: lockScreen
        function onLockStateChanged() {
            if (!lockScreen.locked)
                root.activeOverlay = "";
        }
    }

    IpcHandler {
        target: "screenshot"
        function region(): void {
            Quickshell.execDetached(["niri", "msg", "action", "screenshot"]);
        }
        function fullscreen(): void {
            Quickshell.execDetached(["niri", "msg", "action", "screenshot-screen"]);
        }
    }

    Variants {
        model: Quickshell.screens

        delegate: Scope {
            required property ShellScreen modelData

            BootTransition {
                screen: modelData
                animationEnabled: Boolean(root.shellConfig.getSetting("bootAnimationEnabled"))
                onStarted: root.bootStarted = true
            }

            ShutdownOverlay {
                screen: modelData
                active: root.shuttingDown
                message: root.shutdownMessage
                icon: root.shutdownIcon
            }

            OverviewWallpaper {
                screen: modelData
            }

            DesktopWidgets {
                screen: modelData
                shellConfig: root.shellConfig
                depthService: root.depthServiceRef
                mediaService: mprisService
                systemMetrics: root.systemMetricsRef
                weatherService: weatherService
                wallpaperService: root.wallpaperServiceRef
                editMode: root.desktopWidgetsEditMode
                    && Quickshell.screens.length > 0
                    && modelData.name === Quickshell.screens[0].name
                onEditFinished: root.desktopWidgetsEditMode = false
            }
        }
    }

    Variants {
        model: Quickshell.screens

        delegate: Scope {
            id: screenScope
            required property ShellScreen modelData

            // Top bar layer: Notch + Left Workspaces pill + Right System pills
            PanelWindow {
                id: barWindow
                property bool notchExpanded: false
                property bool launcherMode: false
                property bool smartHoverActive: false
                property bool trayMenuOpen: false
                property var activeTrayMenu: null
                readonly property var trayEntries: (Sni.SystemTray.items.values || [])
                    .filter(item => !(String(item.id || "") + " "
                        + String(item.title || "")).toLowerCase().includes("ibus"))
                readonly property var screenActiveWs: root.niriWorkspaces.find(w =>
                    w.output === screenScope.modelData.name && w.is_active) || null
                readonly property bool hasWindowsInScreenWs: {
                    if (screenActiveWs === null)
                        return false;
                    if (screenActiveWs.active_window_id !== undefined)
                        return screenActiveWs.active_window_id !== null;
                    return root.niriWindows.some(w =>
                        w.workspace_id === screenActiveWs.id);
                }
                readonly property bool workspaceOccupancyReady: root.workspacesReady
                    && screenActiveWs !== null
                    && (screenActiveWs.active_window_id !== undefined
                        || root.windowsReady)
                readonly property bool shouldBeVisible: {
                    const behavior = root.shellConfig.getSetting("barBehavior");
                    if (behavior === "show")
                        return true;
                    if (behavior === "hidden")
                        return false;
                    return !workspaceOccupancyReady || !hasWindowsInScreenWs
                        || smartHoverActive;
                }
                screen: screenScope.modelData
                visible: root.shellConfig.getSetting("barBehavior") !== "hidden"
                onShouldBeVisibleChanged: {
                    if (!shouldBeVisible) {
                        barWindow.notchExpanded = false;
                        barWindow.closeTrayMenu();
                        if (systemTrayModule)
                            systemTrayModule.closePopovers();
                    } else if (root.shellConfig.getSetting("barBehavior") === "smart"
                            && barWindow.workspaceOccupancyReady
                            && barWindow.hasWindowsInScreenWs
                            && !root.overviewOpen) {
                        smartBarHideTimer.restart();
                    }
                }

                function closeTrayMenu() {
                    if (barWindow.activeTrayMenu)
                        barWindow.activeTrayMenu.close();
                    barWindow.activeTrayMenu = null;
                    barWindow.trayMenuOpen = false;
                }

                function closeBarPopovers() {
                    barWindow.notchExpanded = false;
                    barWindow.launcherMode = false;
                    backgroundAppsPill.expanded = false;
                    barWindow.closeTrayMenu();
                    notificationCenter.open = false;
                    systemTrayModule.closePopovers();
                }

                function openNotch(tabIndex) {
                    root.activeOverlay = "";
                    barWindow.launcherMode = false;
                    notificationCenter.open = false;
                    backgroundAppsPill.expanded = false;
                    barWindow.closeTrayMenu();
                    systemTrayModule.closePopovers();
                    const defaultTab = root.shellConfig.getSetting("notchDefaultTab");
                    notchContent.currentTab = tabIndex >= 0 ? tabIndex
                        : (defaultTab === "media" ? 1 : (defaultTab === "system" ? 2 : 0));
                    barWindow.notchExpanded = true;
                }

                function openAppsNotch() {
                    root.activeOverlay = "";
                    notificationCenter.open = false;
                    backgroundAppsPill.expanded = false;
                    barWindow.closeTrayMenu();
                    systemTrayModule.closePopovers();
                    barWindow.launcherMode = true;
                    barWindow.notchExpanded = true;
                }

                Connections {
                    target: root
                    function onLauncherToggleRequestChanged() {
                        if (root.launcherTargetScreen !== screenScope.modelData.name)
                            return;
                        if (barWindow.notchExpanded && barWindow.launcherMode) {
                            barWindow.notchExpanded = false;
                            smartBarHideTimer.restart();
                        } else {
                            barWindow.smartHoverActive = true;
                            barWindow.openAppsNotch();
                        }
                    }
                }

                onNotchExpandedChanged: {
                    if (barWindow.notchExpanded) {
                        notificationCenter.open = false;
                        backgroundAppsPill.expanded = false;
                        barWindow.closeTrayMenu();
                        systemTrayModule.closePopovers();
                    } else if (root.shellConfig.getSetting("barBehavior") === "smart") {
                        barWindow.launcherMode = false;
                        smartBarHideTimer.restart();
                    } else {
                        barWindow.launcherMode = false;
                    }
                }

                function updateSmartHover(hovered) {
                    if (root.shellConfig.getSetting("barBehavior") !== "smart")
                        return;
                    if (hovered) {
                        barWindow.smartHoverActive = true;
                        smartBarHideTimer.stop();
                    } else {
                        smartBarHideTimer.restart();
                    }
                }

                Timer {
                    id: smartBarHideTimer
                    interval: 400
                    repeat: false
                    onTriggered: {
                        if (!leftBarHover.hovered && !notchBarHover.hovered
                                && !rightBarHover.hovered
                                && !backgroundAppsPill.hovered
                                && !barWindow.trayMenuOpen
                                && !barWindow.notchExpanded
                                && !systemTrayModule.wifiMenuOpen
                                && !systemTrayModule.bluetoothMenuOpen
                                && !systemTrayModule.batteryMenuOpen
                                && !systemTrayModule.audioMenuOpen)
                            barWindow.smartHoverActive = false;
                    }
                }

                anchors {
                    top: root.shellConfig.getSetting("barPosition") === "top"
                    bottom: root.shellConfig.getSetting("barPosition") === "bottom"
                    left: true
                    right: true
                }

                // Extra vertical height provides room for subtle MultiEffect drop shadows
                implicitHeight: 288
                exclusiveZone: root.shellConfig.getSetting("reserveBarSpace")
                    && root.shellConfig.getSetting("barBehavior") === "show"
                    ? Number(root.shellConfig.getSetting("barHeight")) : 0
                color: "transparent"

                WlrLayershell.namespace: "shell-propio-bar"
                WlrLayershell.layer: WlrLayer.Top
                WlrLayershell.keyboardFocus: barWindow.notchExpanded
                    && barWindow.launcherMode
                    ? WlrKeyboardFocus.Exclusive : WlrKeyboardFocus.None

                Connections {
                    target: root
                    function onActiveOverlayChanged() {
                        if (root.activeOverlay === "")
                            return;
                        barWindow.notchExpanded = false;
                        backgroundAppsPill.expanded = false;
                        barWindow.closeTrayMenu();
                        notificationCenter.open = false;
                        systemTrayModule.closePopovers();
                    }
                    function onPopoverCloseRequestChanged() {
                        barWindow.closeBarPopovers();
                    }
                    function onOverviewOpenChanged() {
                        if (!root.overviewOpen
                                || root.shellConfig.getSetting("barBehavior") !== "smart")
                            return;
                        barWindow.smartHoverActive = false;
                        barWindow.closeBarPopovers();
                    }
                }

                // Stable input region covering the top/bottom bar strip (and expanded notch when open)
                mask: barWindow.shouldBeVisible
                    ? barInputRegion : emptyBarInputRegion

                Region {
                    id: emptyBarInputRegion
                }

                Region {
                    id: barInputRegion
                    Region {
                        x: 0
                        y: root.shellConfig.getSetting("barPosition") === "bottom"
                            ? Math.max(0, barWindow.height - Number(root.shellConfig.getSetting("barHeight")) - 8)
                            : 0
                        width: barWindow.width
                        height: Number(root.shellConfig.getSetting("barHeight")) + 8
                    }
                    Region {
                        item: barWindow.notchExpanded ? notchContainer : null
                    }
                }

                // Left: Void Linux launcher icon (placeholder) + Niri workspaces capsule
                Row {
                    id: leftCluster
                    spacing: 6
                    opacity: root.bootStarted && !root.shuttingDown
                        && barWindow.shouldBeVisible ? 1 : 0
                    transform: Translate {
                        readonly property int dirSign: root.shellConfig.getSetting("barPosition") === "bottom" ? 1 : -1
                        y: root.bootStarted
                            ? (root.shuttingDown ? 42 * dirSign
                                : (barWindow.shouldBeVisible ? 0 : 28 * dirSign)) : 42 * dirSign
                        Behavior on y {
                            NumberAnimation {
                                duration: barWindow.shouldBeVisible
                                    ? Services.ShellConfig.animationDuration(200)
                                    : Services.ShellConfig.animationDuration(150)
                                easing.type: barWindow.shouldBeVisible
                                    ? Easing.OutCubic : Easing.InCubic
                            }
                        }
                    }
                    Behavior on opacity {
                        NumberAnimation {
                            duration: barWindow.shouldBeVisible
                                ? Services.ShellConfig.animationDuration(200)
                                : Services.ShellConfig.animationDuration(150)
                            easing.type: Easing.OutCubic
                        }
                    }
                    anchors {
                        left: parent.left
                        leftMargin: Number(root.shellConfig.getSetting("barMargin"))
                        top: root.shellConfig.getSetting("barPosition") === "top"
                            ? parent.top : undefined
                        bottom: root.shellConfig.getSetting("barPosition") === "bottom"
                            ? parent.bottom : undefined
                        topMargin: 3
                        bottomMargin: 3
                    }

                    HoverHandler {
                        id: leftBarHover
                        onHoveredChanged: barWindow.updateSmartHover(hovered)
                    }

                    Item {
                        id: launcherPill
                        width: 28
                        height: 28

                        Rectangle {
                            id: launcherBg
                            anchors.fill: parent
                            radius: height / 2
                            color: Services.ShellConfig.bgPrimary
                            visible: false
                            layer.enabled: true
                        }

                        MultiEffect {
                            anchors.fill: launcherBg
                            source: launcherBg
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
                            opacity: launcherMouse.containsMouse ? 1.0 : 0.0
                            Behavior on opacity { NumberAnimation { duration: 120 } }
                        }

                        Text {
                            anchors.centerIn: parent
                            text: String.fromCodePoint(0xf32e)
                            color: Services.ShellConfig.textPrimary
                            font.family: "Symbols Nerd Font"
                            font.pixelSize: 15
                        }

                        MouseArea {
                            id: launcherMouse
                            anchors.fill: parent
                            hoverEnabled: true
                            cursorShape: Qt.PointingHandCursor
                            onClicked: root.requestLauncher(screenScope.modelData.name)
                        }
                    }

                    Workspaces {
                        id: workspacesPill
                        outputName: screenScope.modelData.name
                        visible: Boolean(root.shellConfig.getSetting("showWorkspaces"))
                    }
                }

                // Center: Dynamic S-curve Notch anchored seamlessly at y: 0
                Item {
                    id: notchContainer
                    opacity: root.bootStarted && !root.shuttingDown
                        && barWindow.shouldBeVisible ? 1 : 0
                    transform: Translate {
                        readonly property int dirSign: root.shellConfig.getSetting("barPosition") === "bottom" ? 1 : -1
                        y: root.bootStarted
                            ? (root.shuttingDown ? 42 * dirSign
                                : (barWindow.shouldBeVisible ? 0 : 28 * dirSign)) : 42 * dirSign
                        Behavior on y {
                            NumberAnimation {
                                duration: barWindow.shouldBeVisible
                                    ? Services.ShellConfig.animationDuration(200)
                                    : Services.ShellConfig.animationDuration(150)
                                easing.type: barWindow.shouldBeVisible
                                    ? Easing.OutCubic : Easing.InCubic
                            }
                        }
                    }
                    Behavior on opacity {
                        NumberAnimation {
                            duration: barWindow.shouldBeVisible
                                ? Services.ShellConfig.animationDuration(200)
                                : Services.ShellConfig.animationDuration(150)
                            easing.type: Easing.OutCubic
                        }
                    }
                    anchors {
                        top: root.shellConfig.getSetting("barPosition") === "top"
                            ? parent.top : undefined
                        bottom: root.shellConfig.getSetting("barPosition") === "bottom"
                            ? parent.bottom : undefined
                        horizontalCenter: parent.horizontalCenter
                    }
                    implicitWidth: barWindow.notchExpanded ? 600
                        : Math.max(195, mediaClock.implicitWidth + 15 * 4 + 16)
                    width: implicitWidth
                    height: barWindow.notchExpanded ? 280
                        : Number(root.shellConfig.getSetting("barHeight"))
                    Behavior on implicitWidth {
                        NumberAnimation {
                            duration: Services.ShellConfig.animationDuration(220)
                            easing.type: Easing.OutQuart
                        }
                    }
                    Behavior on height {
                        NumberAnimation {
                            duration: Services.ShellConfig.animationDuration(220)
                            easing.type: Easing.OutQuart
                        }
                    }

                    HoverHandler {
                        id: notchBarHover
                        onHoveredChanged: barWindow.updateSmartHover(hovered)
                    }

                    HoverHandler {
                        id: notchHover
                        onHoveredChanged: {
                            if (root.shellConfig.getSetting("notchOpenMode") !== "hover")
                                return;
                            if (hovered)
                                notchOpenTimer.restart();
                            else
                                notchCloseTimer.restart();
                        }
                    }

                    Timer {
                        id: notchOpenTimer
                        interval: Number(root.shellConfig.getSetting("notchOpenDelay"))
                        repeat: false
                        onTriggered: barWindow.openNotch(-1)
                    }

                    Timer {
                        id: notchCloseTimer
                        interval: Number(root.shellConfig.getSetting("notchCloseDelay"))
                        repeat: false
                        onTriggered: {
                            if (!notchHover.hovered && !notchExpandedHover.hovered)
                                barWindow.notchExpanded = false;
                        }
                    }

                    NotchShape {
                        id: notchShape
                        anchors.fill: parent
                        notchHeight: parent.height
                        fixedWidth: parent.width
                        curveRadius: 15
                        fillColor: Services.ShellConfig.bgPrimary
                        horizontalPadding: 8
                        inverted: root.shellConfig.getSetting("barPosition") === "bottom"
                    }

                    MediaClock {
                        id: mediaClock
                        mediaService: mprisService
                        clockVisible: Boolean(root.shellConfig.getSetting("showClock"))
                        compactMediaVisible: Boolean(root.shellConfig.getSetting("showCompactMedia"))
                        anchors.fill: parent
                        clip: true
                        opacity: barWindow.notchExpanded ? 0 : 1
                        visible: opacity > 0.01
                        Behavior on opacity {
                            NumberAnimation {
                                duration: Services.ShellConfig.animationDuration(140)
                                easing.type: Easing.OutCubic
                            }
                        }
                        onDashboardRequested: barWindow.openNotch(0)
                        onMediaRequested: barWindow.openNotch(1)
                    }

                    Item {
                        id: notchExpandedSurface
                        anchors.fill: parent
                        clip: true
                        enabled: barWindow.notchExpanded
                        visible: barWindow.notchExpanded || opacity > 0.01
                        opacity: barWindow.notchExpanded ? 1 : 0
                        Behavior on opacity {
                            NumberAnimation {
                                duration: Services.ShellConfig.animationDuration(150)
                                easing.type: Easing.OutCubic
                            }
                        }

                        HoverHandler {
                            id: notchExpandedHover
                            onHoveredChanged: {
                                if (!hovered) {
                                    notchCloseTimer.restart();
                                } else {
                                    notchCloseTimer.stop();
                                }
                            }
                        }

                        NotchContent {
                            id: notchContent
                            visible: !barWindow.launcherMode || opacity > 0.01
                            opacity: barWindow.launcherMode ? 0 : 1
                            width: 600
                            height: 280
                            anchors.horizontalCenter: parent.horizontalCenter
                            anchors.top: root.shellConfig.getSetting("barPosition") === "top"
                                ? parent.top : undefined
                            anchors.bottom: root.shellConfig.getSetting("barPosition") === "bottom"
                                ? parent.bottom : undefined
                            mediaService: mprisService
                            systemMetrics: root.systemMetricsRef
                            showProgress: Boolean(root.shellConfig.getSetting("notchShowProgress"))
                            Behavior on opacity {
                                NumberAnimation { duration: 140 }
                            }
                        }

                        NotchAppsView {
                            anchors.fill: parent
                            anchors.leftMargin: 28
                            anchors.rightMargin: 28
                            anchors.topMargin: 8
                            anchors.bottomMargin: 18
                            shellConfig: root.shellConfig
                            active: barWindow.notchExpanded && barWindow.launcherMode
                            opacity: active ? 1 : 0
                            visible: opacity > 0.01
                            enabled: active
                            onCloseRequested: {
                                barWindow.launcherMode = false;
                                barWindow.notchExpanded = false;
                            }
                            onSettingsRequested: root.toggleOverlay("settings")
                            Behavior on opacity {
                                NumberAnimation { duration: 140 }
                            }
                        }
                    }

                    WheelHandler {
                        onWheel: event => {
                            const delta = event.angleDelta.y !== 0
                                ? event.angleDelta.y : event.pixelDelta.y;
                            if (delta === 0)
                                return;
                            if (!barWindow.notchExpanded
                                    || (notchContent.currentTab === 1
                                        && notchContent.mediaPlayerHovered))
                                return;
                            event.accepted = true;
                            if (notchWheelDebounce.running) {
                                notchWheelDebounce.restart();
                                return;
                            }
                            notchContent.stepTab(delta > 0 ? -1 : 1);
                            notchWheelDebounce.restart();
                        }
                    }

                    Timer {
                        id: notchWheelDebounce
                        interval: 140
                        repeat: false
                    }
                }

                // Right: Notification bell + Minimalist black system pills/circles
                Row {
                    id: rightCluster
                    spacing: 6
                    opacity: root.bootStarted && !root.shuttingDown
                        && barWindow.shouldBeVisible ? 1 : 0
                    transform: Translate {
                        readonly property int dirSign: root.shellConfig.getSetting("barPosition") === "bottom" ? 1 : -1
                        y: root.bootStarted
                            ? (root.shuttingDown ? 42 * dirSign
                                : (barWindow.shouldBeVisible ? 0 : 28 * dirSign)) : 42 * dirSign
                        Behavior on y {
                            NumberAnimation {
                                duration: barWindow.shouldBeVisible
                                    ? Services.ShellConfig.animationDuration(200)
                                    : Services.ShellConfig.animationDuration(150)
                                easing.type: barWindow.shouldBeVisible
                                    ? Easing.OutCubic : Easing.InCubic
                            }
                        }
                    }
                    Behavior on opacity {
                        NumberAnimation {
                            duration: barWindow.shouldBeVisible
                                ? Services.ShellConfig.animationDuration(200)
                                : Services.ShellConfig.animationDuration(150)
                            easing.type: Easing.OutCubic
                        }
                    }
                    anchors {
                        right: parent.right
                        rightMargin: Number(root.shellConfig.getSetting("barMargin"))
                        top: root.shellConfig.getSetting("barPosition") === "top"
                            ? parent.top : undefined
                        bottom: root.shellConfig.getSetting("barPosition") === "bottom"
                            ? parent.bottom : undefined
                        topMargin: 3
                        bottomMargin: 3
                    }

                    HoverHandler {
                        id: rightBarHover
                        onHoveredChanged: barWindow.updateSmartHover(hovered)
                    }

                    NotificationCenter {
                        id: notificationCenter
                        service: notificationService
                        parentWindow: barWindow
                        visible: Boolean(root.shellConfig.getSetting("showNotifications"))
                        onOpenChanged: {
                            if (open) {
                                backgroundAppsPill.expanded = false;
                                barWindow.closeTrayMenu();
                                systemTrayModule.closePopovers();
                                barWindow.notchExpanded = false;
                            }
                        }
                    }

                    Item {
                        id: backgroundAppsPill
                        property bool expanded: false
                        readonly property bool hovered: trayHover.hovered
                        visible: barWindow.trayEntries.length > 0
                        height: 28
                        implicitWidth: expanded
                            ? 16 + barWindow.trayEntries.length * 18
                                + Math.max(0, barWindow.trayEntries.length - 1) * 4
                            : 28
                        width: visible ? implicitWidth : 0
                        Behavior on implicitWidth {
                            NumberAnimation {
                                duration: 200
                                easing.type: Easing.OutCubic
                            }
                        }

                        Rectangle {
                            anchors.fill: parent
                            radius: height / 2
                            color: backgroundAppsPill.hovered
                                ? Services.ShellConfig.bgHover : Services.ShellConfig.bgPrimary
                            border.width: 1
                            border.color: Services.ShellConfig.borderSubtle
                        }

                        Text {
                            visible: !backgroundAppsPill.expanded
                            anchors.centerIn: parent
                            text: String.fromCodePoint(0xf0141)
                            color: backgroundAppsPill.hovered
                                ? Services.ShellConfig.accentColor
                                : Services.ShellConfig.textPrimary
                            font.family: "Symbols Nerd Font"
                            font.pixelSize: 15
                        }

                        Row {
                            id: trayIconsRow
                            anchors.centerIn: parent
                            spacing: 4
                            visible: backgroundAppsPill.expanded

                            Repeater {
                                model: barWindow.trayEntries

                                delegate: Item {
                                    id: trayIconButton
                                    required property var modelData
                                    width: 18
                                    height: 18

                                    TrayMenuPopover {
                                        id: trayMenuPopup
                                        parentWindow: barWindow
                                        anchorItem: trayIconButton
                                        anchorHovered: trayIconHover.hovered
                                        menu: trayIconButton.modelData.menu
                                        title: String(trayIconButton.modelData.title
                                            || trayIconButton.modelData.id || "Aplicación")
                                        isBottom: root.shellConfig.getSetting("barPosition") === "bottom"
                                        onMenuOpened: {
                                            barWindow.activeTrayMenu = trayMenuPopup;
                                            barWindow.trayMenuOpen = true;
                                        }
                                        onMenuClosed: {
                                            trayMenuFallback.stop();
                                            if (barWindow.activeTrayMenu === trayMenuPopup)
                                                barWindow.activeTrayMenu = null;
                                            barWindow.trayMenuOpen = false;
                                            if (!trayHover.hovered)
                                                trayCollapseTimer.restart();
                                        }
                                        onCloseRequested: trayMenuPopup.close()
                                    }

                                    QsMenuAnchor {
                                        id: nativeTrayMenu
                                        menu: trayIconButton.modelData.menu
                                        anchor.window: barWindow
                                        anchor.item: trayIconButton
                                        onOpened: {
                                            barWindow.activeTrayMenu = nativeTrayMenu;
                                            barWindow.trayMenuOpen = true;
                                        }
                                        onClosed: {
                                            if (barWindow.activeTrayMenu === nativeTrayMenu)
                                                barWindow.activeTrayMenu = null;
                                            barWindow.trayMenuOpen = false;
                                            if (!trayHover.hovered)
                                                trayCollapseTimer.restart();
                                        }
                                    }

                                    Timer {
                                        id: trayMenuFallback
                                        interval: 180
                                        repeat: false
                                        onTriggered: {
                                            if (!trayMenuPopup.open || trayMenuPopup.entryCount > 0)
                                                return;
                                            trayMenuPopup.close();
                                            nativeTrayMenu.open();
                                        }
                                    }

                                    HoverHandler {
                                        id: trayIconHover
                                    }

                                    Image {
                                        id: trayIcon
                                        anchors.fill: parent
                                        source: trayIconButton.modelData.icon
                                        sourceSize: Qt.size(
                                            Math.ceil(width * Screen.devicePixelRatio * 2),
                                            Math.ceil(height * Screen.devicePixelRatio * 2))
                                        fillMode: Image.PreserveAspectFit
                                        asynchronous: true
                                        smooth: true
                                        mipmap: true
                                        visible: status === Image.Ready
                                    }

                                    Text {
                                        anchors.centerIn: parent
                                        visible: trayIcon.status !== Image.Ready
                                        text: String(trayIconButton.modelData.title
                                            || trayIconButton.modelData.id || "•").charAt(0)
                                        color: Services.ShellConfig.textPrimary
                                        font.family: "Red Hat Text"
                                        font.pixelSize: 12
                                        font.weight: Font.Bold
                                    }

                                    MouseArea {
                                        anchors.fill: parent
                                        acceptedButtons: Qt.LeftButton | Qt.RightButton
                                        cursorShape: Qt.PointingHandCursor
                                        onClicked: mouse => {
                                            const item = trayIconButton.modelData;
                                            if (mouse.button === Qt.LeftButton && !item.onlyMenu) {
                                                item.activate();
                                            } else if (item.hasMenu) {
                                                if (barWindow.activeTrayMenu === trayMenuPopup
                                                        || barWindow.activeTrayMenu === nativeTrayMenu) {
                                                    barWindow.closeTrayMenu();
                                                    return;
                                                }
                                                if (barWindow.activeTrayMenu
                                                        && barWindow.activeTrayMenu !== trayMenuPopup)
                                                    barWindow.closeTrayMenu();
                                                trayMenuPopup.open = true;
                                                trayMenuFallback.restart();
                                            }
                                        }
                                    }
                                }
                            }
                        }

                        HoverHandler {
                            id: trayHover
                            onHoveredChanged: {
                                if (hovered) {
                                    backgroundAppsPill.expanded = true;
                                    trayCollapseTimer.stop();
                                    barWindow.updateSmartHover(true);
                                } else {
                                    trayCollapseTimer.restart();
                                    barWindow.updateSmartHover(false);
                                }
                            }
                        }

                        Timer {
                            id: trayCollapseTimer
                            interval: 250
                            repeat: false
                            onTriggered: {
                                if (!trayHover.hovered && !barWindow.trayMenuOpen)
                                    backgroundAppsPill.expanded = false;
                            }
                        }
                    }

                    SystemTray {
                        id: systemTrayModule
                        parentWindow: barWindow
                        bluetoothService: bluetoothService
                        shellConfig: root.shellConfig
                        daemonService: daemonService
                        Component.onCompleted: root.systemTrayRef = systemTrayModule
                        onPowerMenuRequested: root.toggleOverlay("power")
                    }

                    Connections {
                        target: systemTrayModule
                        function onWifiMenuOpenChanged() {
                            if (systemTrayModule.wifiMenuOpen) {
                                backgroundAppsPill.expanded = false;
                                barWindow.closeTrayMenu();
                                notificationCenter.open = false;
                                barWindow.notchExpanded = false;
                            }
                        }
                        function onBluetoothMenuOpenChanged() {
                            if (systemTrayModule.bluetoothMenuOpen) {
                                backgroundAppsPill.expanded = false;
                                barWindow.closeTrayMenu();
                                notificationCenter.open = false;
                                barWindow.notchExpanded = false;
                            }
                        }
                        function onAudioMenuOpenChanged() {
                            if (systemTrayModule.audioMenuOpen) {
                                backgroundAppsPill.expanded = false;
                                barWindow.closeTrayMenu();
                                notificationCenter.open = false;
                                barWindow.notchExpanded = false;
                            }
                        }
                        function onBatteryMenuOpenChanged() {
                            if (systemTrayModule.batteryMenuOpen) {
                                backgroundAppsPill.expanded = false;
                                barWindow.closeTrayMenu();
                                notificationCenter.open = false;
                                barWindow.notchExpanded = false;
                            }
                        }
                    }

                    Item {
                        id: settingsPill
                        width: root.shellConfig.getSetting("showSettingsButton") ? 28 : 0
                        height: 28
                        visible: root.shellConfig.getSetting("showSettingsButton")

                        Rectangle {
                            anchors.fill: parent
                            radius: height / 2
                            color: Services.ShellConfig.bgPrimary
                            border.width: 1
                            border.color: Services.ShellConfig.borderSubtle
                        }

                        Text {
                            anchors.centerIn: parent
                            text: String.fromCodePoint(0xf0493)
                            color: settingsMouse.containsMouse
                                ? Services.ShellConfig.accentColor : Services.ShellConfig.textPrimary
                            font.family: "Symbols Nerd Font"
                            font.pixelSize: 14
                        }

                        MouseArea {
                            id: settingsMouse
                            anchors.fill: parent
                            hoverEnabled: true
                            cursorShape: Qt.PointingHandCursor
                            onClicked: {
                                notificationCenter.open = false;
                                backgroundAppsPill.expanded = false;
                                barWindow.closeTrayMenu();
                                systemTrayModule.closePopovers();
                                barWindow.notchExpanded = false;
                                root.toggleOverlay("settings");
                            }
                        }
                    }
                }

            }

            PanelWindow {
                id: barRevealEdge
                screen: screenScope.modelData
                anchors {
                    top: root.shellConfig.getSetting("barPosition") === "top"
                    bottom: root.shellConfig.getSetting("barPosition") === "bottom"
                    left: true
                    right: true
                }
                implicitHeight: 4
                exclusiveZone: 0
                color: "transparent"
                visible: root.shellConfig.getSetting("barBehavior") === "smart"
                    && barWindow.workspaceOccupancyReady && !root.overviewOpen
                    && barWindow.hasWindowsInScreenWs
                    && !barWindow.shouldBeVisible

                WlrLayershell.namespace: "shell-propio-bar-reveal"
                WlrLayershell.layer: WlrLayer.Top
                WlrLayershell.keyboardFocus: WlrKeyboardFocus.None

                mask: Region {
                    Region { item: edgeRevealStrip }
                }

                Item {
                    id: edgeRevealStrip
                    anchors.fill: parent

                    HoverHandler {
                        id: edgeRevealHover
                        onHoveredChanged: barWindow.updateSmartHover(hovered)
                    }
                }
            }

            // Floating top-right notification popups
            NotificationPopup {
                screen: screenScope.modelData
                service: notificationService
            }

            // Bottom-center OSD popup for volume & brightness
            OsdPopup {
                screen: screenScope.modelData
                service: osdService
            }

            // Screen frame layer: 4 inverted rounded corners flush with screen edges
            ScreenFrame {
                screen: screenScope.modelData
                borderHeight: 0
                cornerRadius: 16
                frameColor: Services.ShellConfig.bgPrimary
            }
        }
    }
}
