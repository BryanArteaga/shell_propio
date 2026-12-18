pragma Singleton

import QtQuick
import Quickshell
import Quickshell.Io

Item {
    id: root

    width: 0
    height: 0
    visible: false

    property string wallpaperStyle: "hancore"
    property string widgetsStyle: "off"
    property string wallpaperFitMode: "fill"
    property string themeMode: "adaptive"
    property string adaptiveAccent: "#cba6f7"
    property string adaptiveAccentSecondary: "#94e2d5"
    readonly property string themePolarity: root.getSetting("themePolarity")
    readonly property string colorSchemeMode: root.getSetting("colorSchemeMode")
    readonly property real surfaceTintIntensity: Number(root.getSetting("surfaceTintIntensity"))
    readonly property bool syncNiriTheme: Boolean(root.getSetting("syncNiriTheme"))
    readonly property string customAccent: root.getSetting("customAccent")
    property color accentColor: "#cba6f7"
    property color accentSecondary: "#94e2d5"
    property color bgPrimary: "#000000"
    property color bgCard: "#0d0e14"
    property color bgHover: "#151722"
    property color borderSubtle: "#1a1b26"
    property color textPrimary: "#cdd6f4"
    property color textSecondary: "#9aa0b0"
    property color accentContainer: "#302743"
    property color textOnAccent: "#000000"
    property color surfaceVariant: "#171923"
    readonly property color accent: root.accentColor
    readonly property color primary: root.accentColor
    readonly property color textOnPrimary: root.textOnAccent
    readonly property color secondary: root.accentSecondary
    readonly property color surface: root.bgPrimary
    readonly property color surfaceContainer: root.bgCard
    readonly property color outline: root.borderSubtle
    readonly property color effectiveAccentColor: root.themeMode === "lila"
        ? "#cba6f7" : (root.themeMode === "custom"
            ? root.getSetting("customAccent") : root.adaptiveAccent)
    readonly property color accentDim: root.accentWithAlpha(0.18)
    readonly property color accentMuted: root.accentWithAlpha(0.48)
    readonly property color borderMuted: root.accentWithAlpha(0.3)
    property bool userChangedStyle: false
    property bool userChangedWidgetsStyle: false
    property bool userChangedWallpaperFitMode: false
    property bool userChangedThemeMode: false
    property bool userChangedAdaptiveAccent: false
    property bool loaded: false
    property string pendingStyle: ""
    property string pendingWidgetsStyle: ""
    property string pendingWallpaperFitMode: ""
    property string pendingThemeMode: ""
    property string pendingAdaptiveAccent: ""
    property var settings: ({})
    readonly property var settingDefaults: ({
        themeMode: "adaptive",
        themePolarity: "dark",
        colorSchemeMode: "adaptive",
        surfaceTintIntensity: 0.45,
        syncNiriTheme: true,
        adaptiveAccent: "#cba6f7",
        adaptiveAccentSecondary: "#94e2d5",
        adaptivePalette: ({}),
        customAccent: "#cba6f7",
        wallpaperStyle: "hancore",
        wallpaperFitMode: "fill",
        widgetsStyle: "off",
        desktopWidgets: [],
        desktopWidgetsManaged: false,
        wallpaperDirectory: Quickshell.env("HOME") + "/Pictures/Wallpapers",
        weatherLocation: "auto:ip",
        radiusMode: "standard",
        modalBackdropOpacity: 0.6,
        animationSpeed: 1.0,
        reducedMotion: false,
        bootAnimationEnabled: true,
        shutdownAnimationEnabled: true,
        barBehavior: "show",
        reserveBarSpace: true,
        barPosition: "top",
        barHeight: 32,
        barMargin: 18,
        notchOpenMode: "click",
        notchOpenDelay: 180,
        notchCloseDelay: 250,
        notchDefaultTab: "dashboard",
        notchShowProgress: true,
        showWorkspaces: true,
        showClock: true,
        showCompactMedia: true,
        showNotifications: true,
        showKeyboardLayout: true,
        showSettingsButton: true,
        showBrightness: true,
        showVolume: true,
        showWifi: true,
        showBluetooth: true,
        hideBluetoothWhenOff: false,
        showBattery: true,
        transitionEffect: "zoom",
        transitionDuration: 650,
        autoRotateWallpapers: false,
        autoRotateMinutes: 30,
        depthClock24h: true,
        depthShowSeconds: false,
        depthClockY: 14,
        depthClockFontSize: 135,
        nothingClockEnabled: true,
        nothingClockShowBackground: false,
        nothingMetricsEnabled: true,
        nothingMediaEnabled: true,
        widgetMargin: 48,
        launcherWidth: 520,
        launcherHeight: 420,
        launcherDescriptions: true,
        launcherIcons: true,
        launcherMaxResults: 8,
        clipboardMaxEntries: 50,
        clipboardImageLabels: true,
        notificationPosition: "top-right",
        notificationTimeout: 5,
        notificationsDnd: false,
        osdEnabled: true,
        osdPosition: "bottom-center",
        osdTimeout: 1500,
        volumeLimit: 150,
        systemMetricsInterval: 2000,
        lockTimeout: 300,
        monitorOffTimeout: 600
    })

    Behavior on accentColor {
        ColorAnimation {
            duration: root.animationDuration(800)
            easing.type: Easing.InOutCubic
        }
    }
    Behavior on accentSecondary {
        ColorAnimation {
            duration: root.animationDuration(800)
            easing.type: Easing.InOutCubic
        }
    }
    Behavior on bgPrimary {
        ColorAnimation {
            duration: root.animationDuration(800)
            easing.type: Easing.InOutCubic
        }
    }
    Behavior on bgCard {
        ColorAnimation {
            duration: root.animationDuration(800)
            easing.type: Easing.InOutCubic
        }
    }
    Behavior on bgHover {
        ColorAnimation {
            duration: root.animationDuration(800)
            easing.type: Easing.InOutCubic
        }
    }
    Behavior on borderSubtle {
        ColorAnimation {
            duration: root.animationDuration(800)
            easing.type: Easing.InOutCubic
        }
    }
    Behavior on textPrimary {
        ColorAnimation {
            duration: root.animationDuration(800)
            easing.type: Easing.InOutCubic
        }
    }
    Behavior on textSecondary {
        ColorAnimation {
            duration: root.animationDuration(800)
            easing.type: Easing.InOutCubic
        }
    }
    Behavior on accentContainer {
        ColorAnimation {
            duration: root.animationDuration(800)
            easing.type: Easing.InOutCubic
        }
    }
    Behavior on textOnAccent {
        ColorAnimation {
            duration: root.animationDuration(800)
            easing.type: Easing.InOutCubic
        }
    }
    Behavior on surfaceVariant {
        ColorAnimation {
            duration: root.animationDuration(800)
            easing.type: Easing.InOutCubic
        }
    }

    function accentWithAlpha(alpha) {
        return Qt.rgba(root.accentColor.r, root.accentColor.g,
            root.accentColor.b, Math.max(0, Math.min(1, alpha)));
    }

    function animationDuration(baseDuration) {
        if (root.getSetting("reducedMotion")
                || Number(root.getSetting("animationSpeed")) <= 0)
            return 0;
        return Math.max(0, Math.round(baseDuration
            * Number(root.getSetting("animationSpeed"))));
    }

    function refreshAccent() {
        root.accentColor = root.effectiveAccentColor;
    }

    function getSetting(key) {
        if (root.settings && root.settings[key] !== undefined)
            return root.settings[key];
        return root.settingDefaults[key];
    }

    function setSetting(key, value) {
        switch (key) {
        case "themeMode":
            root.setThemeMode(String(value));
            return;
        case "themePolarity":
            if (value !== "dark" && value !== "light") {
                console.warn("ShellConfig: unsupported theme polarity:", value);
                return;
            }
            root.persistValue(key, value);
            return;
        case "colorSchemeMode":
            if (["faithful", "adaptive", "vibrant", "monochrome", "obsidian"]
                    .indexOf(value) < 0) {
                console.warn("ShellConfig: unsupported color scheme:", value);
                return;
            }
            root.persistValue(key, value);
            return;
        case "surfaceTintIntensity":
            if (!Number.isFinite(Number(value))) {
                console.warn("ShellConfig: surface tint intensity must be numeric");
                return;
            }
            root.persistValue(key, Math.max(0, Math.min(1, Number(value))));
            return;
        case "syncNiriTheme":
            root.persistValue(key, Boolean(value));
            return;
        case "barBehavior":
            if (value !== "show" && value !== "hidden" && value !== "smart") {
                console.warn("ShellConfig: unsupported bar behavior:", value);
                return;
            }
            root.persistValue(key, value);
            return;
        case "reserveBarSpace":
            if (typeof value !== "boolean") {
                console.warn("ShellConfig: reserveBarSpace must be boolean");
                return;
            }
            root.persistValue(key, value);
            return;
        case "adaptiveAccent":
            root.setAdaptiveAccent(String(value));
            return;
        case "customAccent":
            if (typeof value !== "string" || !/^#[0-9a-fA-F]{6}$/.test(value)) {
                console.warn("ShellConfig: invalid custom accent:", value);
                return;
            }
            root.persistValue(key, value);
            root.setThemeMode("custom");
            return;
        case "weatherLocation":
            if (typeof value !== "string" || value.trim().length === 0) {
                console.warn("ShellConfig: weather location must not be empty");
                return;
            }
            root.persistValue(key, value.trim());
            return;
        case "wallpaperStyle":
            root.setWallpaperStyle(String(value));
            return;
        case "wallpaperFitMode":
            root.setWallpaperFitMode(String(value));
            return;
        case "widgetsStyle":
            root.setWidgetsStyle(String(value));
            return;
        case "desktopWidgets":
            if (!Array.isArray(value)) {
                console.warn("ShellConfig: desktopWidgets must be an array");
                return;
            }
            root.persistDesktopWidgets(value);
            return;
        }

        if (root.settingDefaults[key] === undefined) {
            console.warn("ShellConfig: unsupported setting:", key);
            return;
        }
        root.persistValue(key, value);
    }

    function resetDefaults() {
        root.userChangedStyle = false;
        root.userChangedWidgetsStyle = false;
        root.userChangedWallpaperFitMode = false;
        root.userChangedThemeMode = false;
        root.userChangedAdaptiveAccent = false;
        root.wallpaperStyle = root.settingDefaults.wallpaperStyle;
        root.widgetsStyle = root.settingDefaults.widgetsStyle;
        root.wallpaperFitMode = root.settingDefaults.wallpaperFitMode;
        root.themeMode = root.settingDefaults.themeMode;
        root.adaptiveAccent = root.settingDefaults.adaptiveAccent;
        root.adaptiveAccentSecondary = root.settingDefaults.adaptiveAccentSecondary;
        root.settings = Object.assign({}, root.settingDefaults);
        root.refreshAccent();
        if (root.loaded)
            root.writeSettings();
    }

    function setThemeMode(mode) {
        if (mode !== "adaptive" && mode !== "lila" && mode !== "custom") {
            console.warn("ShellConfig: unsupported theme mode:", mode);
            return;
        }

        root.userChangedThemeMode = true;
        root.themeMode = mode;
        root.refreshAccent();
        if (!root.loaded) {
            root.pendingThemeMode = mode;
            return;
        }
        root.settings = Object.assign({}, root.settings, {
            themeMode: mode,
            colorSchemeMode: mode === "adaptive" ? "adaptive" : "obsidian"
        });
        root.writeSettings();
    }

    function setAdaptiveAccent(accent) {
        if (typeof accent !== "string" || !/^#[0-9a-fA-F]{6}$/.test(accent)) {
            console.warn("ShellConfig: invalid adaptive accent:", accent);
            return;
        }

        root.userChangedAdaptiveAccent = true;
        root.adaptiveAccent = accent;
        root.refreshAccent();
        if (!root.loaded) {
            root.pendingAdaptiveAccent = accent;
            return;
        }
        root.persistValue("adaptiveAccent", accent);
    }

    function isValidAdaptivePalette(palette) {
        if (!palette || typeof palette !== "object"
                || !palette.dark || !palette.light)
            return false;
        const requiredRoles = [
            "source_color", "primary", "on_primary", "primary_container",
            "on_primary_container", "secondary", "on_secondary",
            "secondary_container", "on_secondary_container", "surface",
            "on_surface", "surface_variant", "on_surface_variant",
            "surface_container", "surface_container_high", "outline",
            "outline_variant"
        ];
        return ["dark", "light"].every(mode => requiredRoles.every(role =>
            typeof palette[mode][role] === "string"
                && /^#[0-9a-fA-F]{6}$/.test(palette[mode][role])));
    }

    function setAdaptivePalette(primary, secondary, palette) {
        if (typeof primary !== "string" || !/^#[0-9a-fA-F]{6}$/.test(primary)
                || typeof secondary !== "string"
                || !/^#[0-9a-fA-F]{6}$/.test(secondary)
                || !root.isValidAdaptivePalette(palette)) {
            console.warn("ShellConfig: invalid extracted wallpaper palette");
            return;
        }
        root.adaptiveAccent = primary;
        root.adaptiveAccentSecondary = secondary;
        const updatedSettings = Object.assign({}, root.settings, {
            adaptiveAccent: primary,
            adaptiveAccentSecondary: secondary,
            adaptivePalette: palette
        });
        root.settings = updatedSettings;
        if (root.loaded)
            root.writeSettings();
    }

    function setWallpaperFitMode(mode) {
        if (mode !== "fill" && mode !== "fit" && mode !== "stretch"
                && mode !== "center" && mode !== "tile") {
            console.warn("ShellConfig: unsupported wallpaper fit mode:", mode);
            return;
        }

        root.userChangedWallpaperFitMode = true;
        root.wallpaperFitMode = mode;
        if (!root.loaded) {
            root.pendingWallpaperFitMode = mode;
            return;
        }
        root.persistValue("wallpaperFitMode", mode);
    }

    function setWallpaperStyle(style) {
        if (style !== "hancore" && style !== "carousel" && style !== "fan") {
            console.warn("ShellConfig: unsupported wallpaper style:", style);
            return;
        }

        root.userChangedStyle = true;
        root.wallpaperStyle = style;
        if (!root.loaded) {
            root.pendingStyle = style;
            return;
        }
        root.persistStyle(style);
    }

    function setWidgetsStyle(style) {
        if (style !== "depth" && style !== "nothing" && style !== "off") {
            console.warn("ShellConfig: unsupported widgets style:", style);
            return;
        }

        root.userChangedWidgetsStyle = true;
        root.widgetsStyle = style;
        if (!root.loaded) {
            root.pendingWidgetsStyle = style;
            return;
        }
        root.persistValue("widgetsStyle", style);
    }

    function persistStyle(style) {
        root.persistValue("wallpaperStyle", style);
    }

    function persistValue(key, value) {
        const updatedSettings = Object.assign({}, root.settings);
        updatedSettings[key] = value;
        root.settings = updatedSettings;
        root.writeSettings();
    }

    function persistDesktopWidgets(widgets) {
        const normalizedWidgets = root.normalizeDesktopWidgets(widgets);
        const updatedSettings = Object.assign({}, root.settings, {
            desktopWidgets: normalizedWidgets,
            desktopWidgetsManaged: true
        });
        root.settings = updatedSettings;
        root.writeSettings();
    }

    function normalizeDesktopWidgets(widgets) {
        return widgets.map((widget, index) => {
            if (!widget || typeof widget !== "object" || Array.isArray(widget)) {
                console.warn("ShellConfig: skipping invalid desktop widget at index", index);
                return null;
            }
            const normalized = Object.assign({}, widget);
            const rawScale = normalized.scale === undefined ? 1 : Number(normalized.scale);
            const legacyScale = Number.isFinite(rawScale) && rawScale > 0 ? rawScale : 1;
            if (normalized.scale !== undefined
                    && (!Number.isFinite(rawScale) || rawScale <= 0))
                console.warn("ShellConfig: invalid legacy widget scale at index", index);
            const rawWidth = Number(normalized.width);
            const rawHeight = Number(normalized.height);
            const width = Number.isFinite(rawWidth) && rawWidth > 0 ? rawWidth : 280;
            const height = Number.isFinite(rawHeight) && rawHeight > 0 ? rawHeight : 160;
            const x = Number(normalized.x);
            const y = Number(normalized.y);
            if (normalized.scale !== undefined) {
                normalized.x = (Number.isFinite(x) ? x : 0)
                    - width * (legacyScale - 1) / 2;
                normalized.y = (Number.isFinite(y) ? y : 0)
                    - height * (legacyScale - 1) / 2;
            } else {
                normalized.x = Number.isFinite(x) ? x : 0;
                normalized.y = Number.isFinite(y) ? y : 0;
            }
            normalized.width = Math.max(120, width * legacyScale);
            normalized.height = Math.max(88, height * legacyScale);
            delete normalized.scale;
            return normalized;
        }).filter(widget => widget !== null);
    }

    property bool _writePending: false

    function writeSettings() {
        root._writePending = true;
        writeDebounceTimer.restart();
    }

    function _flushWriteSettings() {
        if (configWriter.running) {
            root._writePending = true;
            return;
        }
        root._writePending = false;
        configWriter.exec([
            "sh", "-c",
            "mkdir -p \"$HOME/.config/quickshell\" && tmp=$(mktemp \"$HOME/.config/quickshell/.shell_config.XXXXXX\") && printf '%s\\n' \"$1\" > \"$tmp\" && mv -f \"$tmp\" \"$HOME/.config/quickshell/shell_config.json\"",
            "shell-config",
            JSON.stringify(root.settings, null, 2)
        ]);
    }

    Timer {
        id: writeDebounceTimer
        interval: 150
        repeat: false
        onTriggered: root._flushWriteSettings()
    }

    function loadSettings(data) {
        if (data.trim()) {
            try {
                const loadedSettings = JSON.parse(data);
                if (loadedSettings && typeof loadedSettings === "object"
                        && !Array.isArray(loadedSettings)) {
                    root.settings = Object.assign({}, root.settingDefaults, loadedSettings);
                    if (!Array.isArray(root.settings.desktopWidgets)) {
                        console.warn("ShellConfig: desktopWidgets must be an array");
                        root.settings.desktopWidgets = [];
                    } else
                        root.settings.desktopWidgets =
                            root.normalizeDesktopWidgets(root.settings.desktopWidgets);
                    if (typeof root.settings.desktopWidgetsManaged !== "boolean")
                        root.settings.desktopWidgetsManaged = false;
                    if (root.settings.themePolarity !== "dark"
                            && root.settings.themePolarity !== "light") {
                        console.warn("ShellConfig: invalid themePolarity in shell_config.json");
                        root.settings.themePolarity = root.settingDefaults.themePolarity;
                    }
                    if (["faithful", "adaptive", "vibrant", "monochrome", "obsidian"]
                            .indexOf(root.settings.colorSchemeMode) < 0) {
                        console.warn("ShellConfig: invalid colorSchemeMode in shell_config.json");
                        root.settings.colorSchemeMode = root.settingDefaults.colorSchemeMode;
                    }
                    if (!Number.isFinite(Number(root.settings.surfaceTintIntensity))) {
                        console.warn("ShellConfig: invalid surfaceTintIntensity in shell_config.json");
                        root.settings.surfaceTintIntensity = root.settingDefaults.surfaceTintIntensity;
                    } else {
                        root.settings.surfaceTintIntensity = Math.max(0,
                            Math.min(1, Number(root.settings.surfaceTintIntensity)));
                    }
                    if (typeof root.settings.syncNiriTheme !== "boolean")
                        root.settings.syncNiriTheme = root.settingDefaults.syncNiriTheme;
                    if (root.settings.barBehavior !== "show"
                            && root.settings.barBehavior !== "hidden"
                            && root.settings.barBehavior !== "smart") {
                        console.warn("ShellConfig: invalid barBehavior in shell_config.json");
                        root.settings.barBehavior = root.settingDefaults.barBehavior;
                    }
                    if (typeof root.settings.reserveBarSpace !== "boolean")
                        root.settings.reserveBarSpace = root.settingDefaults.reserveBarSpace;
                    if (typeof root.settings.customAccent !== "string"
                            || !/^#[0-9a-fA-F]{6}$/.test(root.settings.customAccent)) {
                        console.warn("ShellConfig: invalid customAccent in shell_config.json");
                        root.settings.customAccent = root.settingDefaults.customAccent;
                    }
                    if (typeof root.settings.weatherLocation !== "string"
                            || root.settings.weatherLocation.trim().length === 0) {
                        console.warn("ShellConfig: invalid weatherLocation in shell_config.json");
                        root.settings.weatherLocation = root.settingDefaults.weatherLocation;
                    } else {
                        root.settings.weatherLocation = root.settings.weatherLocation.trim();
                    }
                    if (typeof root.settings.adaptiveAccentSecondary !== "string"
                            || !/^#[0-9a-fA-F]{6}$/.test(root.settings.adaptiveAccentSecondary)) {
                        console.warn("ShellConfig: invalid adaptiveAccentSecondary in shell_config.json");
                        root.settings.adaptiveAccentSecondary = root.settingDefaults.adaptiveAccentSecondary;
                    } else {
                        root.adaptiveAccentSecondary = root.settings.adaptiveAccentSecondary;
                    }
                    if (root.settings.adaptivePalette
                            && Object.keys(root.settings.adaptivePalette).length > 0
                            && !root.isValidAdaptivePalette(root.settings.adaptivePalette)) {
                        console.warn("ShellConfig: invalid adaptivePalette in shell_config.json");
                        root.settings.adaptivePalette = ({});
                    }
                    if (!root.userChangedStyle
                            && (loadedSettings.wallpaperStyle === "hancore"
                                || loadedSettings.wallpaperStyle === "carousel"
                                || loadedSettings.wallpaperStyle === "fan")) {
                        root.wallpaperStyle = loadedSettings.wallpaperStyle;
                    } else if (loadedSettings.wallpaperStyle !== undefined
                            && loadedSettings.wallpaperStyle !== "hancore"
                            && loadedSettings.wallpaperStyle !== "carousel"
                            && loadedSettings.wallpaperStyle !== "fan") {
                        console.warn("ShellConfig: invalid wallpaperStyle in shell_config.json");
                    }

                    if (!root.userChangedWidgetsStyle
                            && (loadedSettings.widgetsStyle === "depth"
                                || loadedSettings.widgetsStyle === "nothing"
                                || loadedSettings.widgetsStyle === "off")) {
                        root.widgetsStyle = loadedSettings.widgetsStyle;
                    } else if (loadedSettings.widgetsStyle !== undefined
                            && loadedSettings.widgetsStyle !== "depth"
                            && loadedSettings.widgetsStyle !== "nothing"
                            && loadedSettings.widgetsStyle !== "off") {
                        console.warn("ShellConfig: invalid widgetsStyle in shell_config.json");
                    }

                    if (!root.userChangedWallpaperFitMode
                            && (loadedSettings.wallpaperFitMode === "fill"
                                || loadedSettings.wallpaperFitMode === "fit"
                                || loadedSettings.wallpaperFitMode === "stretch"
                                || loadedSettings.wallpaperFitMode === "center"
                                || loadedSettings.wallpaperFitMode === "tile")) {
                        root.wallpaperFitMode = loadedSettings.wallpaperFitMode;
                    } else if (loadedSettings.wallpaperFitMode !== undefined
                            && loadedSettings.wallpaperFitMode !== "fill"
                            && loadedSettings.wallpaperFitMode !== "fit"
                            && loadedSettings.wallpaperFitMode !== "stretch"
                            && loadedSettings.wallpaperFitMode !== "center"
                            && loadedSettings.wallpaperFitMode !== "tile") {
                        console.warn("ShellConfig: invalid wallpaperFitMode in shell_config.json");
                    }

                    if (!root.userChangedThemeMode
                            && (loadedSettings.themeMode === "adaptive"
                                || loadedSettings.themeMode === "lila"
                                || loadedSettings.themeMode === "custom")) {
                        root.themeMode = loadedSettings.themeMode;
                    } else if (loadedSettings.themeMode !== undefined
                            && loadedSettings.themeMode !== "adaptive"
                            && loadedSettings.themeMode !== "lila"
                            && loadedSettings.themeMode !== "custom") {
                        console.warn("ShellConfig: invalid themeMode in shell_config.json");
                    }

                    if (!root.userChangedAdaptiveAccent
                            && typeof loadedSettings.adaptiveAccent === "string"
                            && /^#[0-9a-fA-F]{6}$/.test(loadedSettings.adaptiveAccent)) {
                        root.adaptiveAccent = loadedSettings.adaptiveAccent;
                    } else if (loadedSettings.adaptiveAccent !== undefined
                            && (typeof loadedSettings.adaptiveAccent !== "string"
                                || !/^#[0-9a-fA-F]{6}$/.test(loadedSettings.adaptiveAccent))) {
                        console.warn("ShellConfig: invalid adaptiveAccent in shell_config.json");
                    }
                } else {
                    console.warn("ShellConfig: shell_config.json must contain a JSON object");
                }
            } catch (error) {
                console.warn("ShellConfig: could not parse shell_config.json:", error);
            }
        }

        root.loaded = true;
        root.refreshAccent();
        if (root.pendingStyle.length > 0) {
            const style = root.pendingStyle;
            root.pendingStyle = "";
            root.persistStyle(style);
        }
        if (root.pendingWidgetsStyle.length > 0) {
            const style = root.pendingWidgetsStyle;
            root.pendingWidgetsStyle = "";
            root.persistValue("widgetsStyle", style);
        }
        if (root.pendingWallpaperFitMode.length > 0) {
            const mode = root.pendingWallpaperFitMode;
            root.pendingWallpaperFitMode = "";
            root.persistValue("wallpaperFitMode", mode);
        }
        if (root.pendingThemeMode.length > 0) {
            const mode = root.pendingThemeMode;
            root.pendingThemeMode = "";
            root.settings = Object.assign({}, root.settings, {
                themeMode: mode,
                colorSchemeMode: mode === "adaptive" ? "adaptive" : "obsidian"
            });
            root.writeSettings();
        }
        if (root.pendingAdaptiveAccent.length > 0) {
            const accent = root.pendingAdaptiveAccent;
            root.pendingAdaptiveAccent = "";
            root.persistValue("adaptiveAccent", accent);
        }
    }

    Process {
        id: configReader
        command: [
            "sh", "-c",
            "if [ -r \"$HOME/.config/quickshell/shell_config.json\" ]; then cat \"$HOME/.config/quickshell/shell_config.json\"; fi"
        ]
        running: true

        stdout: StdioCollector {
            onStreamFinished: root.loadSettings(text)
        }
        stderr: StdioCollector {
            onStreamFinished: {
                if (text.trim())
                    console.warn("ShellConfig: config read failed:", text.trim());
            }
        }

        onExited: (exitCode, exitStatus) => {
            if (exitCode !== 0) {
                console.warn("ShellConfig: config read failed with exit code", exitCode);
                root.loadSettings("");
            }
        }
    }

    Process {
        id: configWriter

        stderr: StdioCollector {
            onStreamFinished: {
                if (text.trim())
                    console.warn("ShellConfig: config write failed:", text.trim());
            }
        }

        onExited: (exitCode, exitStatus) => {
            if (exitCode !== 0)
                console.warn("ShellConfig: could not persist settings (exit", exitCode, ")");
            if (root._writePending)
                root._flushWriteSettings();
        }
    }
}
