import QtQuick
import QtQuick.Effects
import Quickshell
import Quickshell.Io
import Quickshell.Wayland

import "components"
import "modules"
import "services" as Services

ShellRoot {
    id: root

    property string activeOverlay: ""
    readonly property var shellConfig: Services.ShellConfig
    readonly property var depthServiceRef: desktopDepthService

    function toggleOverlay(name) {
        root.activeOverlay = root.activeOverlay === name ? "" : name;
    }

    Services.NotificationService {
        id: notificationService
    }

    Services.OsdService {
        id: osdService
    }

    Services.MediaService {
        id: mprisService
    }

    Services.SystemMetrics {
        id: systemMetrics
    }

    Services.BluetoothService {
        id: bluetoothService
    }

    Services.ClipboardService {
        id: clipboardService
    }

    Services.WallpaperService {
        id: wallpaperService
    }

    Services.DepthService {
        id: desktopDepthService
        enabled: root.shellConfig.widgetsStyle === "depth"
    }

    IpcHandler {
        target: "widgets"
        function setStyle(style: string): void {
            root.shellConfig.setWidgetsStyle(style);
        }
    }

    AppLauncher {
        shellConfig: root.shellConfig
        active: root.activeOverlay === "apps"
        onToggleRequested: root.toggleOverlay("apps")
        onCloseRequested: root.activeOverlay = ""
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

            DesktopWidgets {
                screen: modelData
                shellConfig: root.shellConfig
                depthService: root.depthServiceRef
                mediaService: mprisService
                systemMetrics: systemMetrics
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
                readonly property int compactNotchWidth: Math.max(84, mediaClock.implicitWidth + 76)
                screen: screenScope.modelData

                function openNotch(tabIndex) {
                    root.activeOverlay = "";
                    notificationCenter.open = false;
                    systemTrayModule.closePopovers();
                    notchContent.currentTab = tabIndex;
                    barWindow.notchExpanded = true;
                }

                anchors {
                    top: true
                    left: true
                    right: true
                }

                // Extra vertical height provides room for subtle MultiEffect drop shadows
                implicitHeight: 288
                exclusiveZone: 32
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
                mask: Region {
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
                }

                // Left: Void Linux launcher icon (placeholder) + Niri workspaces capsule
                Row {
                    id: leftCluster
                    spacing: 6
                    anchors {
                        left: parent.left
                        leftMargin: 18
                        top: parent.top
                        topMargin: 3
                    }

                    Item {
                        id: launcherPill
                        width: 28
                        height: 28

                        Rectangle {
                            id: launcherBg
                            anchors.fill: parent
                            radius: height / 2
                            color: "#000000"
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
                            color: "#18ffffff"
                            opacity: launcherMouse.containsMouse ? 1.0 : 0.0
                            Behavior on opacity { NumberAnimation { duration: 120 } }
                        }

                        Text {
                            anchors.centerIn: parent
                            text: String.fromCodePoint(0xf32e)
                            color: "#ffffff"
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
                    }
                }

                // Center: Dynamic S-curve Notch anchored seamlessly at y: 0
                Item {
                    id: notchContainer
                    anchors {
                        top: parent.top
                        horizontalCenter: parent.horizontalCenter
                    }
                    width: barWindow.notchExpanded ? 600 : barWindow.compactNotchWidth
                    height: barWindow.notchExpanded ? 280 : 32

                    NotchShape {
                        id: compactNotchShape
                        anchors.centerIn: parent
                        notchHeight: 32
                        curveRadius: 15
                        fillColor: "#000000"
                        contentWidth: mediaClock.implicitWidth
                        horizontalPadding: 8
                        visible: !barWindow.notchExpanded
                    }

                    MediaClock {
                        id: mediaClock
                        mediaService: mprisService
                        anchors {
                            horizontalCenter: parent.horizontalCenter
                            top: parent.top
                        }
                        visible: !barWindow.notchExpanded
                        onDashboardRequested: barWindow.openNotch(0)
                        onMediaRequested: barWindow.openNotch(1)
                    }

                    Item {
                        id: notchExpandedSurface
                        width: 600
                        height: 280
                        anchors.horizontalCenter: parent.horizontalCenter
                        anchors.top: parent.top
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
                                if (!hovered)
                                    barWindow.notchExpanded = false;
                            }
                        }

                        NotchShape {
                            id: notchShape
                            anchors.fill: parent
                            notchHeight: 280
                            fixedWidth: 600
                            curveRadius: 15
                            fillColor: "#000000"
                        }

                        NotchContent {
                            id: notchContent
                            anchors.fill: parent
                            mediaService: mprisService
                            systemMetrics: systemMetrics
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
                    anchors {
                        right: parent.right
                        rightMargin: 18
                        top: parent.top
                        topMargin: 3
                    }

                    NotificationCenter {
                        id: notificationCenter
                        service: notificationService
                        parentWindow: barWindow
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
                        onPowerMenuRequested: root.toggleOverlay("power")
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
                frameColor: "#000000"
            }
        }
    }
}
