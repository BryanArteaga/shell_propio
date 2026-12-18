import Quickshell
import Quickshell.Io

Scope {
    id: root
    required property var shell
    required property var osdService
    required property var mediaService
    required property var lockScreen

    IpcHandler {
        target: "settings"
        function toggle(): void {
            root.shell.toggleOverlay("settings");
        }
    }

    IpcHandler {
        target: "apps"
        function toggle(): void {
            const primaryScreen = Quickshell.screens.length > 0
                ? Quickshell.screens[0].name : "";
            root.shell.requestLauncher(primaryScreen);
        }
    }

    IpcHandler {
        target: "power"
        function toggle(): void {
            root.shell.toggleOverlay("power");
        }
    }

    IpcHandler {
        target: "osd"
        function showCapsLock(enabled: bool): void {
            root.osdService.showCapsLock(enabled);
        }
        function showCamera(enabled: bool): void {
            root.osdService.showCamera(enabled);
        }
        function showTouchpad(enabled: bool): void {
            root.osdService.showTouchpad(enabled);
        }
        function toggleTouchpad(): void {
            root.osdService.toggleTouchpad();
        }
    }

    IpcHandler {
        target: "audio"
        function volumeUp(): void {
            root.shell.adjustVolumePercent(5);
        }
        function volumeDown(): void {
            root.shell.adjustVolumePercent(-5);
        }
        function mute(): void {
            root.shell.toggleSystemMute(false);
        }
        function micMute(): void {
            root.shell.toggleSystemMute(true);
        }
    }

    IpcHandler {
        target: "brightness"
        function up(): void {
            root.shell.adjustBrightnessPercent(5);
        }
        function down(): void {
            root.shell.adjustBrightnessPercent(-5);
        }
    }

    IpcHandler {
        target: "popovers"
        function close(): void {
            root.shell.popoverCloseRequest++;
            if (root.shell.systemTrayRef)
                root.shell.systemTrayRef.closePopovers();
        }
    }

    IpcHandler {
        target: "widgets"
        function setStyle(style: string): void {
            root.shell.shellConfig.setWidgetsStyle(style);
        }
        function edit(): void {
            root.shell.activeOverlay = "";
            root.shell.desktopWidgetsEditMode = true;
        }
    }

    IpcHandler {
        target: "theme"
        function setMode(mode: string): void {
            root.shell.shellConfig.setThemeMode(mode);
        }
        function setProfile(profile: string): void {
            root.shell.shellConfig.setSetting("colorSchemeMode", profile);
        }
    }

    IpcHandler {
        target: "media"
        function toggle(): void {
            const player = root.mediaService.activePlayer;
            if (player)
                player.togglePlaying();
        }
        function previous(): void {
            const player = root.mediaService.activePlayer;
            if (player && player.canGoPrevious)
                player.previous();
        }
        function next(): void {
            const player = root.mediaService.activePlayer;
            if (player && player.canGoNext)
                player.next();
        }
        function stop(): void {
            const player = root.mediaService.activePlayer;
            if (player)
                player.stop();
        }
    }

    IpcHandler {
        target: "lockscreen"
        function lock(): void {
            root.shell.activeOverlay = "lockscreen";
            root.lockScreen.locked = true;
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
}
