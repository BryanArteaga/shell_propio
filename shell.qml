//@ pragma UseQApplication
import QtQuick
import Quickshell
import Quickshell.Io
import Quickshell.Networking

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
    readonly property var daemonServiceRef: daemonService
    readonly property var bluetoothServiceRef: bluetoothService
    readonly property var clipboardServiceRef: clipboardService
    readonly property var notificationServiceRef: notificationService
    readonly property var osdServiceRef: osdService
    readonly property var weatherServiceRef: weatherService
    readonly property var shellConfig: Services.ShellConfig
    readonly property var depthServiceRef: desktopDepthService
    readonly property var systemMetricsRef: systemMetrics
    readonly property string shellRootPath: String(Quickshell.shellDir)
    readonly property string shellRootQuoted: "'" + root.shellRootPath.replace(/'/g, "'\\''") + "'"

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
                root.shellRootPath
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

    ShellIpc {
        shell: root
        osdService: root.osdServiceRef
        mediaService: mprisService
        lockScreen: lockScreen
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

    NiriEventCoordinator {
        id: niriEventCoordinator
        shell: root
        daemonService: root.daemonServiceRef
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
    }

    Services.OsdService {
        id: osdService
        daemonService: root.daemonServiceRef
        enabled: Boolean(root.shellConfig.getSetting("osdEnabled"))
        timeoutMs: Number(root.shellConfig.getSetting("osdTimeout"))
        maxVolume: Number(root.shellConfig.getSetting("volumeLimit"))
    }

    Services.MediaService {
        id: mprisService
    }

    Services.SystemMetrics {
        id: systemMetrics
        daemonService: root.daemonServiceRef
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
        wallpaperService: root.wallpaperServiceRef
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
            "qs -p " + root.shellRootQuoted + " ipc call lockscreen lock",
            "timeout", String(root.shellConfig.getSetting("monitorOffTimeout")),
            "niri msg action power-off-monitors",
            "resume", "niri msg action power-on-monitors",
            "before-sleep", "qs -p " + root.shellRootQuoted + " ipc call lockscreen lock"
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

    Connections {
        target: root
        function onActiveOverlayChanged() {
            if (root.activeOverlay !== "")
                root.desktopWidgetsEditMode = false;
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
        wallpaperService: root.wallpaperServiceRef
        systemTray: root.systemTrayRef
        bluetoothService: root.bluetoothServiceRef
        notificationService: root.notificationServiceRef
        clipboardService: root.clipboardServiceRef
        osdService: root.osdServiceRef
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
        clipboardService: root.clipboardServiceRef
        active: root.activeOverlay === "clipboard"
        onToggleRequested: root.toggleOverlay("clipboard")
        onCloseRequested: root.activeOverlay = ""
    }

    WallpaperSwitcher {
        wallpaperService: root.wallpaperServiceRef
        shellConfig: root.shellConfig
        active: root.activeOverlay === "wallpaper"
        onToggleRequested: root.toggleOverlay("wallpaper")
        onCloseRequested: root.activeOverlay = ""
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
                weatherService: root.weatherServiceRef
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

        delegate: ScreenBar {
            shell: root
            notificationService: root.notificationServiceRef
            daemonService: root.daemonServiceRef
            osdService: root.osdServiceRef
            mediaService: mprisService
            systemMetrics: root.systemMetricsRef
            weatherService: root.weatherServiceRef
            bluetoothService: root.bluetoothServiceRef
        }
    }
}
