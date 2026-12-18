import QtQuick
import QtQuick.Effects
import QtQuick.Layouts
import Quickshell
import Quickshell.Services.SystemTray as Sni
import Quickshell.Wayland
import ".." as Components
import "../../modules"
import "../../services" as Services

Scope {
    id: root
    required property ShellScreen modelData
    required property var shell
    required property var notificationService
    required property var daemonService
    required property var osdService
    required property var mediaService
    required property var systemMetrics
    required property var weatherService
    required property var bluetoothService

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
        readonly property var screenActiveWs: shell.niriWorkspaces.find(w =>
            w.output === root.modelData.name && w.is_active) || null
        readonly property bool hasWindowsInScreenWs: {
            if (screenActiveWs === null)
                return false;
            if (screenActiveWs.active_window_id !== undefined)
                return screenActiveWs.active_window_id !== null;
            return shell.niriWindows.some(w =>
                w.workspace_id === screenActiveWs.id);
        }
        readonly property bool workspaceOccupancyReady: shell.workspacesReady
            && screenActiveWs !== null
            && (screenActiveWs.active_window_id !== undefined
                || shell.windowsReady)
        readonly property bool hasOpenBarPanel: barWindow.notchExpanded
            || barWindow.trayMenuOpen
            || (notificationCenter && notificationCenter.open)
            || (backgroundAppsPill && backgroundAppsPill.expanded)
            || (systemTrayModule && (systemTrayModule.wifiMenuOpen
                || systemTrayModule.bluetoothMenuOpen
                || systemTrayModule.batteryMenuOpen
                || systemTrayModule.audioMenuOpen))
        readonly property bool shouldBeVisible: {
            const behavior = shell.shellConfig.getSetting("barBehavior");
            if (behavior === "show")
                return true;
            if (behavior === "hidden")
                return false;
            return !workspaceOccupancyReady || !hasWindowsInScreenWs
                || smartHoverActive || hasOpenBarPanel;
        }
        screen: root.modelData
        visible: shell.shellConfig.getSetting("barBehavior") !== "hidden"
        onShouldBeVisibleChanged: {
            if (!shouldBeVisible) {
                barWindow.notchExpanded = false;
                barWindow.closeTrayMenu();
                if (systemTrayModule)
                    systemTrayModule.closePopovers();
            } else if (shell.shellConfig.getSetting("barBehavior") === "smart"
                    && barWindow.workspaceOccupancyReady
                    && barWindow.hasWindowsInScreenWs
                    && !shell.overviewOpen) {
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
            shell.activeOverlay = "";
            barWindow.launcherMode = false;
            notificationCenter.open = false;
            backgroundAppsPill.expanded = false;
            barWindow.closeTrayMenu();
            systemTrayModule.closePopovers();
            const defaultTab = shell.shellConfig.getSetting("notchDefaultTab");
            notchContent.currentTab = tabIndex >= 0 ? tabIndex
                : (defaultTab === "media" ? 1 : (defaultTab === "system" ? 2 : 0));
            barWindow.notchExpanded = true;
        }

        function openAppsNotch() {
            shell.activeOverlay = "";
            notificationCenter.open = false;
            backgroundAppsPill.expanded = false;
            barWindow.closeTrayMenu();
            systemTrayModule.closePopovers();
            barWindow.launcherMode = true;
            barWindow.notchExpanded = true;
        }

        Connections {
            target: shell
            function onLauncherToggleRequestChanged() {
                if (shell.launcherTargetScreen !== root.modelData.name)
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
            } else if (shell.shellConfig.getSetting("barBehavior") === "smart") {
                barWindow.launcherMode = false;
                smartBarHideTimer.restart();
            } else {
                barWindow.launcherMode = false;
            }
        }

        function updateSmartHover(hovered) {
            if (shell.shellConfig.getSetting("barBehavior") !== "smart")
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
                        && !backgroundAppsPill.hovered)
                    barWindow.smartHoverActive = false;
            }
        }

        anchors {
            top: shell.shellConfig.getSetting("barPosition") === "top"
            bottom: shell.shellConfig.getSetting("barPosition") === "bottom"
            left: true
            right: true
        }

        // Extra vertical height provides room for subtle MultiEffect drop shadows
        implicitHeight: 288
        exclusiveZone: shell.shellConfig.getSetting("reserveBarSpace")
            && shell.shellConfig.getSetting("barBehavior") === "show"
            ? Number(shell.shellConfig.getSetting("barHeight")) : 0
        color: "transparent"

        WlrLayershell.namespace: "shell-propio-bar"
        WlrLayershell.layer: WlrLayer.Top
        WlrLayershell.keyboardFocus: barWindow.notchExpanded
            && barWindow.launcherMode
            ? WlrKeyboardFocus.Exclusive : WlrKeyboardFocus.None

        Connections {
            target: shell
            function onActiveOverlayChanged() {
                if (shell.activeOverlay === "")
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
                if (!shell.overviewOpen
                        || shell.shellConfig.getSetting("barBehavior") !== "smart")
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
                y: shell.shellConfig.getSetting("barPosition") === "bottom"
                    ? Math.max(0, barWindow.height - Number(shell.shellConfig.getSetting("barHeight")) - 8)
                    : 0
                width: barWindow.width
                height: Number(shell.shellConfig.getSetting("barHeight")) + 8
            }
            Region {
                item: barWindow.notchExpanded ? notchContainer : null
            }
        }

        // Left: Void Linux launcher icon (placeholder) + Niri workspaces capsule
        Row {
            id: leftCluster
            spacing: 6
            opacity: shell.bootStarted && !shell.shuttingDown
                && barWindow.shouldBeVisible ? 1 : 0
            transform: Translate {
                readonly property int dirSign: shell.shellConfig.getSetting("barPosition") === "bottom" ? 1 : -1
                y: shell.bootStarted
                    ? (shell.shuttingDown ? 42 * dirSign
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
                leftMargin: Number(shell.shellConfig.getSetting("barMargin"))
                top: shell.shellConfig.getSetting("barPosition") === "top"
                    ? parent.top : undefined
                bottom: shell.shellConfig.getSetting("barPosition") === "bottom"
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
                    onClicked: shell.requestLauncher(root.modelData.name)
                }
            }

            Workspaces {
                id: workspacesPill
                outputName: root.modelData.name
                visible: Boolean(shell.shellConfig.getSetting("showWorkspaces"))
            }
        }

        // Center: Dynamic S-curve Notch anchored seamlessly at y: 0
        Item {
            id: notchContainer
            opacity: shell.bootStarted && !shell.shuttingDown
                && barWindow.shouldBeVisible ? 1 : 0
            transform: Translate {
                readonly property int dirSign: shell.shellConfig.getSetting("barPosition") === "bottom" ? 1 : -1
                y: shell.bootStarted
                    ? (shell.shuttingDown ? 42 * dirSign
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
                top: shell.shellConfig.getSetting("barPosition") === "top"
                    ? parent.top : undefined
                bottom: shell.shellConfig.getSetting("barPosition") === "bottom"
                    ? parent.bottom : undefined
                horizontalCenter: parent.horizontalCenter
            }
            implicitWidth: barWindow.notchExpanded ? 600
                : Math.max(195, mediaClock.implicitWidth + 15 * 4 + 16)
            width: implicitWidth
            height: barWindow.notchExpanded ? 280
                : Number(shell.shellConfig.getSetting("barHeight"))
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
                    if (shell.shellConfig.getSetting("notchOpenMode") !== "hover")
                        return;
                    if (hovered)
                        notchOpenTimer.restart();
                    else
                        notchCloseTimer.restart();
                }
            }

            Timer {
                id: notchOpenTimer
                interval: Number(shell.shellConfig.getSetting("notchOpenDelay"))
                repeat: false
                onTriggered: barWindow.openNotch(-1)
            }

            Timer {
                id: notchCloseTimer
                interval: Number(shell.shellConfig.getSetting("notchCloseDelay"))
                repeat: false
                onTriggered: {
                    if (!notchHover.hovered && !notchExpandedHover.hovered)
                        barWindow.notchExpanded = false;
                }
            }

            Components.NotchShape {
                id: notchShape
                anchors.fill: parent
                notchHeight: parent.height
                fixedWidth: parent.width
                curveRadius: 15
                fillColor: Services.ShellConfig.bgPrimary
                horizontalPadding: 8
                inverted: shell.shellConfig.getSetting("barPosition") === "bottom"
            }

            MediaClock {
                id: mediaClock
                mediaService: root.mediaService
                clockVisible: Boolean(shell.shellConfig.getSetting("showClock"))
                compactMediaVisible: Boolean(shell.shellConfig.getSetting("showCompactMedia"))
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

                Components.NotchContent {
                    id: notchContent
                    visible: !barWindow.launcherMode || opacity > 0.01
                    opacity: barWindow.launcherMode ? 0 : 1
                    width: 600
                    height: 280
                    anchors.horizontalCenter: parent.horizontalCenter
                    anchors.top: shell.shellConfig.getSetting("barPosition") === "top"
                        ? parent.top : undefined
                    anchors.bottom: shell.shellConfig.getSetting("barPosition") === "bottom"
                        ? parent.bottom : undefined
                    mediaService: root.mediaService
                    systemMetrics: shell.systemMetricsRef
                    showProgress: Boolean(shell.shellConfig.getSetting("notchShowProgress"))
                    Behavior on opacity {
                        NumberAnimation { duration: 140 }
                    }
                }

                Components.NotchAppsView {
                    anchors.fill: parent
                    anchors.leftMargin: 28
                    anchors.rightMargin: 28
                    anchors.topMargin: 8
                    anchors.bottomMargin: 18
                    shellConfig: shell.shellConfig
                    active: barWindow.notchExpanded && barWindow.launcherMode
                    opacity: active ? 1 : 0
                    visible: opacity > 0.01
                    enabled: active
                    onCloseRequested: {
                        barWindow.launcherMode = false;
                        barWindow.notchExpanded = false;
                    }
                    onSettingsRequested: shell.toggleOverlay("settings")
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
            opacity: shell.bootStarted && !shell.shuttingDown
                && barWindow.shouldBeVisible ? 1 : 0
            transform: Translate {
                readonly property int dirSign: shell.shellConfig.getSetting("barPosition") === "bottom" ? 1 : -1
                y: shell.bootStarted
                    ? (shell.shuttingDown ? 42 * dirSign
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
                rightMargin: Number(shell.shellConfig.getSetting("barMargin"))
                top: shell.shellConfig.getSetting("barPosition") === "top"
                    ? parent.top : undefined
                bottom: shell.shellConfig.getSetting("barPosition") === "bottom"
                    ? parent.bottom : undefined
                topMargin: 3
                bottomMargin: 3
            }

            HoverHandler {
                id: rightBarHover
                onHoveredChanged: barWindow.updateSmartHover(hovered)
            }

            Components.NotificationCenter {
                id: notificationCenter
                service: root.notificationService
                parentWindow: barWindow
                visible: Boolean(shell.shellConfig.getSetting("showNotifications"))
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

                            Components.TrayMenuPopover {
                                id: trayMenuPopup
                                parentWindow: barWindow
                                anchorItem: trayIconButton
                                anchorHovered: trayIconHover.hovered
                                menu: trayIconButton.modelData.menu
                                title: String(trayIconButton.modelData.title
                                    || trayIconButton.modelData.id || "Aplicación")
                                isBottom: shell.shellConfig.getSetting("barPosition") === "bottom"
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
                bluetoothService: root.bluetoothService
                shellConfig: shell.shellConfig
                daemonService: root.daemonService
                Component.onCompleted: shell.systemTrayRef = systemTrayModule
                onPowerMenuRequested: shell.toggleOverlay("power")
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
                width: shell.shellConfig.getSetting("showSettingsButton") ? 28 : 0
                height: 28
                visible: shell.shellConfig.getSetting("showSettingsButton")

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
                        shell.toggleOverlay("settings");
                    }
                }
            }
        }

    }

    PanelWindow {
        id: barRevealEdge
        screen: root.modelData
        anchors {
            top: shell.shellConfig.getSetting("barPosition") === "top"
            bottom: shell.shellConfig.getSetting("barPosition") === "bottom"
            left: true
            right: true
        }
        implicitHeight: 4
        exclusiveZone: 0
        color: "transparent"
        visible: shell.shellConfig.getSetting("barBehavior") === "smart"
            && barWindow.workspaceOccupancyReady && !shell.overviewOpen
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
                onHoveredChanged: {
                    if (hovered) {
                        barWindow.smartHoverActive = true;
                        smartBarHideTimer.restart();
                    } else {
                        barWindow.updateSmartHover(false);
                    }
                }
            }
        }
    }

    // Floating top-right notification popups
    Components.NotificationPopup {
        screen: root.modelData
        service: root.notificationService
    }

    // Bottom-center OSD popup for volume & brightness
    Components.OsdPopup {
        screen: root.modelData
        service: root.osdService
    }

    // Screen frame layer: 4 inverted rounded corners flush with screen edges
    Components.ScreenFrame {
        screen: root.modelData
        borderHeight: 0
        cornerRadius: 16
        frameColor: Services.ShellConfig.bgPrimary
    }
}
