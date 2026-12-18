.pragma library

function settingDefaults(homeDirectory) {
    return {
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
        wallpaperDirectory: homeDirectory + "/Pictures/Wallpapers",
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
    };
}

function isValidHexColor(value) {
    return typeof value === "string" && /^#[0-9a-fA-F]{6}$/.test(value);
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
        isValidHexColor(palette[mode][role])));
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

function normalizeLoadedSettings(loadedSettings, defaults) {
    const settings = Object.assign({}, defaults, loadedSettings);
    if (!Array.isArray(settings.desktopWidgets)) {
        console.warn("ShellConfig: desktopWidgets must be an array");
        settings.desktopWidgets = [];
    } else {
        settings.desktopWidgets = normalizeDesktopWidgets(settings.desktopWidgets);
    }
    if (typeof settings.desktopWidgetsManaged !== "boolean")
        settings.desktopWidgetsManaged = false;
    if (settings.themePolarity !== "dark" && settings.themePolarity !== "light") {
        console.warn("ShellConfig: invalid themePolarity in shell_config.json");
        settings.themePolarity = defaults.themePolarity;
    }
    if (["faithful", "adaptive", "vibrant", "monochrome", "obsidian"]
            .indexOf(settings.colorSchemeMode) < 0) {
        console.warn("ShellConfig: invalid colorSchemeMode in shell_config.json");
        settings.colorSchemeMode = defaults.colorSchemeMode;
    }
    if (!Number.isFinite(Number(settings.surfaceTintIntensity))) {
        console.warn("ShellConfig: invalid surfaceTintIntensity in shell_config.json");
        settings.surfaceTintIntensity = defaults.surfaceTintIntensity;
    } else {
        settings.surfaceTintIntensity = Math.max(0,
            Math.min(1, Number(settings.surfaceTintIntensity)));
    }
    if (typeof settings.syncNiriTheme !== "boolean")
        settings.syncNiriTheme = defaults.syncNiriTheme;
    if (settings.barBehavior !== "show"
            && settings.barBehavior !== "hidden"
            && settings.barBehavior !== "smart") {
        console.warn("ShellConfig: invalid barBehavior in shell_config.json");
        settings.barBehavior = defaults.barBehavior;
    }
    if (typeof settings.reserveBarSpace !== "boolean")
        settings.reserveBarSpace = defaults.reserveBarSpace;
    if (!isValidHexColor(settings.customAccent)) {
        console.warn("ShellConfig: invalid customAccent in shell_config.json");
        settings.customAccent = defaults.customAccent;
    }
    if (typeof settings.weatherLocation !== "string"
            || settings.weatherLocation.trim().length === 0) {
        console.warn("ShellConfig: invalid weatherLocation in shell_config.json");
        settings.weatherLocation = defaults.weatherLocation;
    } else {
        settings.weatherLocation = settings.weatherLocation.trim();
    }
    const adaptiveAccentSecondaryValid =
        isValidHexColor(settings.adaptiveAccentSecondary);
    if (!adaptiveAccentSecondaryValid) {
        console.warn("ShellConfig: invalid adaptiveAccentSecondary in shell_config.json");
        settings.adaptiveAccentSecondary = defaults.adaptiveAccentSecondary;
    }
    if (settings.adaptivePalette
            && Object.keys(settings.adaptivePalette).length > 0
            && !isValidAdaptivePalette(settings.adaptivePalette)) {
        console.warn("ShellConfig: invalid adaptivePalette in shell_config.json");
        settings.adaptivePalette = ({});
    }
    if (settings.wallpaperStyle !== undefined
            && settings.wallpaperStyle !== "hancore"
            && settings.wallpaperStyle !== "carousel"
            && settings.wallpaperStyle !== "fan")
        console.warn("ShellConfig: invalid wallpaperStyle in shell_config.json");
    if (settings.widgetsStyle !== undefined
            && settings.widgetsStyle !== "depth"
            && settings.widgetsStyle !== "nothing"
            && settings.widgetsStyle !== "off")
        console.warn("ShellConfig: invalid widgetsStyle in shell_config.json");
    if (settings.wallpaperFitMode !== undefined
            && settings.wallpaperFitMode !== "fill"
            && settings.wallpaperFitMode !== "fit"
            && settings.wallpaperFitMode !== "stretch"
            && settings.wallpaperFitMode !== "center"
            && settings.wallpaperFitMode !== "tile")
        console.warn("ShellConfig: invalid wallpaperFitMode in shell_config.json");
    if (settings.themeMode !== undefined
            && settings.themeMode !== "adaptive"
            && settings.themeMode !== "lila"
            && settings.themeMode !== "custom")
        console.warn("ShellConfig: invalid themeMode in shell_config.json");
    if (settings.adaptiveAccent !== undefined
            && !isValidHexColor(settings.adaptiveAccent))
        console.warn("ShellConfig: invalid adaptiveAccent in shell_config.json");
    return {
        settings: settings,
        adaptiveAccentSecondaryValid: adaptiveAccentSecondaryValid
    };
}
