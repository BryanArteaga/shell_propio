import QtQuick
import QtQuick.Effects
import Quickshell
import Quickshell.Io
import Quickshell.Networking
import Quickshell.Wayland

import "components"
import "modules"
import "services" as Services

ShellRoot {
    id: root

    property string activeOverlay: ""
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

    function hasWindowsOnOutput(outputName) {
        const workspace = root.niriWorkspaces.find(item =>
            item.output === outputName && item.is_active);
        if (!workspace)
            return root.niriWindows.length > 0;
        return root.niriWindows.some(window =>
            window.workspace_id === workspace.id
                || (window.workspace_id === null && window.is_focused
                    && workspace.is_focused));
    }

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
        command: ["niri", "msg", "-j", "windows"]
        running: true
        stdout: StdioCollector {
            onStreamFinished: root.updateNiriWindowCount(text)
        }
        onExited: (exitCode, exitStatus) => {
            if (exitCode !== 0)
                console.warn("Bar: Niri window query failed with exit code", exitCode);
        }
    }

    Process {
        id: initialWorkspacesQuery
        command: ["niri", "msg", "-j", "workspaces"]
        running: true
        stdout: StdioCollector {
            onStreamFinished: root.updateNiriWorkspaces(text)
        }
        onExited: (exitCode, exitStatus) => {
            if (exitCode !== 0)
                console.warn("Bar: Niri workspace query failed with exit code", exitCode);
        }
    }

    Process {
        id: niriWindowEvents
        command: ["niri", "msg", "-j", "event-stream"]
        running: true
        stdout: SplitParser {
            onRead: line => {
                try {
                    const event = JSON.parse(line);
                    if (event.WindowsChanged
                            && Array.isArray(event.WindowsChanged.windows)) {
                        root.updateNiriWindowCount(JSON.stringify(event.WindowsChanged.windows));
                    } else if (event.WorkspacesChanged
                            && Array.isArray(event.WorkspacesChanged.workspaces)) {
                        root.updateNiriWorkspaces(
                            JSON.stringify(event.WorkspacesChanged.workspaces));
                    } else if (event.OverviewOpenedOrClosed) {
                        root.overviewOpen = Boolean(event.OverviewOpenedOrClosed.is_open);
                    }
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
            initialWindowsQuery.running = true;
            initialWorkspacesQuery.running = true;
            niriWindowEvents.running = true;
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

    Services.OsdService {
        id: osdService
        enabled: Boolean(root.shellConfig.getSetting("osdEnabled"))
        timeoutMs: Number(root.shellConfig.getSetting("osdTimeout"))
        maxVolume: Number(root.shellConfig.getSetting("volumeLimit"))
    }

    Services.MediaService {
        id: mprisService
    }

    Services.SystemMetrics {
        id: systemMetrics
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
        active: root.activeOverlay === "apps"
        onToggleRequested: root.toggleOverlay("apps")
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
                property bool smartHoverActive: false
                readonly property int compactNotchWidth: Math.max(84, mediaClock.implicitWidth + 76)
                readonly property bool shouldBeVisible: {
                    const behavior = root.shellConfig.getSetting("barBehavior");
                    if (behavior === "show")
                        return true;
                    if (behavior === "hidden")
                        return false;
                    return root.overviewOpen || !root.windowListReady
                        || !root.hasWindowsOnOutput(screenScope.modelData.name)
                        || smartHoverActive;
                }
                screen: screenScope.modelData
                visible: root.shellConfig.getSetting("barBehavior") !== "hidden"

                function openNotch(tabIndex) {
                    root.activeOverlay = "";
                    notificationCenter.open = false;
                    systemTrayModule.closePopovers();
                    const defaultTab = root.shellConfig.getSetting("notchDefaultTab");
                    notchContent.currentTab = tabIndex >= 0 ? tabIndex
                        : (defaultTab === "media" ? 1 : (defaultTab === "system" ? 2 : 0));
                    barWindow.notchExpanded = true;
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
                    interval: 300
                    repeat: false
                    onTriggered: {
                        if (!edgeRevealHover.hovered && !leftBarHover.hovered
                                && !notchBarHover.hovered && !rightBarHover.hovered)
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
                    && root.shellConfig.getSetting("barBehavior") !== "hidden"
                    ? Number(root.shellConfig.getSetting("barHeight")) : 0
                color: "transparent"

                WlrLayershell.namespace: "shell-propio-bar"
                WlrLayershell.layer: WlrLayer.Top
                WlrLayershell.keyboardFocus: WlrKeyboardFocus.None

                Connections {
                    target: root
                    function onActiveOverlayChanged() {
                        if (root.activeOverlay === "")
                            return;
                        barWindow.notchExpanded = false;
                        notificationCenter.open = false;
                        systemTrayModule.closePopovers();
                    }
                }

                // Only the pills and notch accept pointer input; gaps & shadow area pass clicks through
                mask: barWindow.shouldBeVisible && root.bootStarted
                    ? barInputRegion : emptyBarInputRegion

                Region {
                    id: emptyBarInputRegion
                }

                Region {
                    id: barInputRegion
                    Region {
                        item: launcherPill
                        radius: 14
                    }
                    Region {
                        item: workspacesPill
                        radius: 14
                    }
                    Region {
                        item: notchContainer
                        Region {
                            x: 0
                            y: 0
                            width: 15
                            height: 15
                            intersection: Intersection.Subtract
                        }
                        Region {
                            x: notchContainer.width - 15
                            y: 0
                            width: 15
                            height: 15
                            intersection: Intersection.Subtract
                        }
                        Region {
                            x: 0
                            y: notchContainer.height - 15
                            width: 15
                            height: 15
                            intersection: Intersection.Subtract
                        }
                        Region {
                            x: notchContainer.width - 15
                            y: notchContainer.height - 15
                            width: 15
                            height: 15
                            intersection: Intersection.Subtract
                        }
                    }
                    Region {
                        item: notificationCenter.inputItem
                        radius: 14
                    }
                    Region {
                        item: systemTrayModule.keyboardInputItem
                        radius: 14
                    }
                    Region {
                        item: systemTrayModule.brightnessInputItem
                        radius: 14
                    }
                    Region {
                        item: systemTrayModule.volumeInputItem
                        radius: 14
                    }
                    Region {
                        item: systemTrayModule.wifiInputItem
                        radius: 14
                    }
                    Region {
                        item: systemTrayModule.bluetoothInputItem
                        radius: 14
                    }
                    Region {
                        item: systemTrayModule.powerInputItem
                        radius: 14
                    }
                    Region {
                        item: settingsPill
                        radius: 14
                    }
                }

                // Left: Void Linux launcher icon (placeholder) + Niri workspaces capsule
                Row {
                    id: leftCluster
                    spacing: 6
                    opacity: root.bootStarted && !root.shuttingDown
                        && barWindow.shouldBeVisible ? 1 : 0
                    transform: Translate {
                        y: root.bootStarted
                            ? (root.shuttingDown ? -42 : 0) : -42
                        Behavior on y {
                            NumberAnimation {
                                duration: Services.ShellConfig.animationDuration(420)
                                easing.type: Easing.OutExpo
                            }
                        }
                    }
                    Behavior on opacity {
                        NumberAnimation {
                            duration: Services.ShellConfig.animationDuration(
                                root.bootStarted ? 180 : 420)
                            easing.type: root.bootStarted ? Easing.OutCubic : Easing.OutExpo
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
                            onClicked: root.toggleOverlay("apps")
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
                        y: root.bootStarted
                            ? (root.shuttingDown ? -42 : 0) : -42
                        Behavior on y {
                            NumberAnimation {
                                    duration: Services.ShellConfig.animationDuration(420)
                                easing.type: Easing.OutExpo
                            }
                        }
                    }
                    Behavior on opacity {
                        NumberAnimation {
                            duration: Services.ShellConfig.animationDuration(
                                root.bootStarted ? 180 : 420)
                            easing.type: root.bootStarted ? Easing.OutCubic : Easing.OutExpo
                        }
                    }
                    anchors {
                        top: root.shellConfig.getSetting("barPosition") === "top"
                            ? parent.top : undefined
                        bottom: root.shellConfig.getSetting("barPosition") === "bottom"
                            ? parent.bottom : undefined
                        horizontalCenter: parent.horizontalCenter
                    }
                    width: barWindow.notchExpanded ? 600 : barWindow.compactNotchWidth
                    height: barWindow.notchExpanded ? 280
                        : Number(root.shellConfig.getSetting("barHeight"))
                    Behavior on width {
                        NumberAnimation {
                            duration: Services.ShellConfig.animationDuration(240)
                            easing.type: Easing.OutCubic
                        }
                    }
                    Behavior on height {
                        NumberAnimation {
                            duration: Services.ShellConfig.animationDuration(240)
                            easing.type: Easing.OutCubic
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
                            if (!notchHover.hovered)
                                barWindow.notchExpanded = false;
                        }
                    }

                    NotchShape {
                        id: compactNotchShape
                        anchors.centerIn: parent
                        notchHeight: Number(root.shellConfig.getSetting("barHeight"))
                        curveRadius: 15
                        fillColor: Services.ShellConfig.bgPrimary
                        contentWidth: mediaClock.implicitWidth
                        horizontalPadding: 8
                        visible: !barWindow.notchExpanded
                    }

                    MediaClock {
                        id: mediaClock
                        mediaService: mprisService
                        clockVisible: Boolean(root.shellConfig.getSetting("showClock"))
                        compactMediaVisible: Boolean(root.shellConfig.getSetting("showCompactMedia"))
                        anchors {
                            horizontalCenter: parent.horizontalCenter
                            top: parent.top
                        }
                        visible: !barWindow.notchExpanded
                            && Boolean(root.shellConfig.getSetting("showCompactMedia"))
                        onDashboardRequested: barWindow.openNotch(0)
                        onMediaRequested: barWindow.openNotch(1)
                    }

                    Item {
                        id: notchExpandedSurface
                        width: 600
                        height: 280
                        anchors.horizontalCenter: parent.horizontalCenter
                        anchors.top: root.shellConfig.getSetting("barPosition") === "top"
                            ? parent.top : undefined
                        anchors.bottom: root.shellConfig.getSetting("barPosition") === "bottom"
                            ? parent.bottom : undefined
                        visible: opacity > 0.01
                        opacity: barWindow.notchExpanded ? 1 : 0
                        layer.enabled: true
                        layer.smooth: true
                        layer.textureSize: Qt.size(600, 280)
                        transform: Translate {
                            y: barWindow.notchExpanded ? 0 : -16
                            Behavior on y {
                                NumberAnimation {
                                    duration: 180
                                    easing.type: Easing.OutCubic
                                }
                            }
                        }
                        Behavior on opacity {
                            NumberAnimation {
                                duration: 180
                                easing.type: Easing.OutCubic
                            }
                        }

                        HoverHandler {
                            onHoveredChanged: {
                                if (!hovered) {
                                    notchCloseTimer.restart();
                                } else {
                                    notchCloseTimer.stop();
                                }
                            }
                        }

                        NotchShape {
                            id: notchShape
                            anchors.fill: parent
                            notchHeight: 280
                            fixedWidth: 600
                            curveRadius: 15
                            fillColor: Services.ShellConfig.bgPrimary
                        }

                        NotchContent {
                            id: notchContent
                            anchors.fill: parent
                            mediaService: mprisService
                            systemMetrics: root.systemMetricsRef
                            showProgress: Boolean(root.shellConfig.getSetting("notchShowProgress"))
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
                        y: root.bootStarted
                            ? (root.shuttingDown ? -42 : 0) : -42
                        Behavior on y {
                            NumberAnimation {
                                    duration: Services.ShellConfig.animationDuration(420)
                                easing.type: Easing.OutExpo
                            }
                        }
                    }
                    Behavior on opacity {
                        NumberAnimation {
                            duration: Services.ShellConfig.animationDuration(
                                root.bootStarted ? 180 : 420)
                            easing.type: root.bootStarted ? Easing.OutCubic : Easing.OutExpo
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
                                systemTrayModule.closePopovers();
                                barWindow.notchExpanded = false;
                            }
                        }
                    }

                    SystemTray {
                        id: systemTrayModule
                        parentWindow: barWindow
                        bluetoothService: bluetoothService
                        shellConfig: root.shellConfig
                        Component.onCompleted: root.systemTrayRef = systemTrayModule
                        onPowerMenuRequested: root.toggleOverlay("power")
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
                implicitHeight: 3
                exclusiveZone: 0
                color: "transparent"
                visible: root.shellConfig.getSetting("barBehavior") === "smart"
                    && root.windowListReady && !root.overviewOpen
                    && root.hasWindowsOnOutput(screenScope.modelData.name)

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
