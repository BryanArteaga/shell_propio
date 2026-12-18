import QtQuick
import Quickshell
import Quickshell.Io
import "." as Theme

Item {
    id: root

    Theme.Palette {
        id: palette
    }

    width: 0
    height: 0
    visible: false

    property var shellConfig: null
    property var wallpaperService: null
    property string adaptiveAccent: "#cba6f7"
    property string adaptiveAccentSecondary: "#94e2d5"
    property string kittyErrorColor: "#f38ba8"
    property string kittyTertiaryColor: "#94e2d5"
    property string kittySelectionTextColor: "#ffffff"
    property string kittyBackgroundColor: "#0d0e14"
    property string lastWallpaperPath: ""
    property string lastPaletteSettings: ""
    property string lastExtractionKey: ""
    property string lastObservedProfile: ""
    property string lastStoredPaletteSignature: ""
    property string pendingImagePath: ""
    property string pendingProfile: ""
    property bool extractionPending: false
    property var extractedPalette: ({})
    property int acceptedGeneration: 0
    property int extractionGeneration: 0

    readonly property color accent: shellConfig ? shellConfig.accentColor : "#cba6f7"
    readonly property color accentSecondary: shellConfig ? shellConfig.accentSecondary : "#94e2d5"
    readonly property color bgPrimary: shellConfig ? shellConfig.bgPrimary : "#000000"
    readonly property color bgCard: shellConfig ? shellConfig.bgCard : "#0d0e14"
    readonly property color bgHover: shellConfig ? shellConfig.bgHover : "#1a1b26"
    readonly property color borderSubtle: shellConfig ? shellConfig.borderSubtle : "#1a1b26"
    readonly property color textPrimary: shellConfig ? shellConfig.textPrimary : "#cdd6f4"
    readonly property color textSecondary: shellConfig ? shellConfig.textSecondary : "#a6adc8"
    readonly property color accentContainer: shellConfig ? shellConfig.accentContainer : "#302743"
    readonly property color textOnAccent: shellConfig ? shellConfig.textOnAccent : "#000000"
    readonly property color surfaceVariant: shellConfig ? shellConfig.surfaceVariant : "#171923"
    readonly property color primary: accent
    readonly property color secondary: accentSecondary
    readonly property color surface: bgPrimary
    readonly property color surfaceContainer: bgCard
    readonly property color outline: borderSubtle
    readonly property string polarity: shellConfig ? shellConfig.themePolarity : "dark"
    readonly property string profile: shellConfig ? shellConfig.colorSchemeMode : "obsidian"
    readonly property real surfaceTintIntensity: shellConfig ? shellConfig.surfaceTintIntensity : 0.35

    function paletteSettingsSignature() {
        if (!shellConfig)
            return ""
        return [
            shellConfig.themePolarity, shellConfig.colorSchemeMode,
            shellConfig.surfaceTintIntensity, shellConfig.themeMode,
            shellConfig.customAccent, adaptiveAccent, adaptiveAccentSecondary,
            shellConfig.syncNiriTheme
        ].join("|")
    }

    Component.onCompleted: {
        if (shellConfig) {
            adaptiveAccent = shellConfig.adaptiveAccent || "#cba6f7"
            adaptiveAccentSecondary = shellConfig.adaptiveAccentSecondary || "#94e2d5"
            const storedPalette = shellConfig.getSetting("adaptivePalette")
            if (shellConfig.isValidAdaptivePalette(storedPalette))
                extractedPalette = storedPalette
            lastStoredPaletteSignature = JSON.stringify(storedPalette || {})
            lastObservedProfile = shellConfig.colorSchemeMode
            lastPaletteSettings = paletteSettingsSignature()
            applyPalette()
        }
        if (wallpaperService && wallpaperService.currentPath)
            queueExtraction(wallpaperService.currentPath, true)
    }

    function applyPalette() {
        if (!shellConfig)
            return

        const colors = palette.calculate(shellConfig, extractedPalette,
            adaptiveAccent, adaptiveAccentSecondary)
        shellConfig.accentColor = colors.accentColor
        shellConfig.accentSecondary = colors.accentSecondary
        shellConfig.bgPrimary = colors.bgPrimary
        shellConfig.bgCard = colors.bgCard
        shellConfig.bgHover = colors.bgHover
        shellConfig.borderSubtle = colors.borderSubtle
        shellConfig.textPrimary = colors.textPrimary
        shellConfig.textSecondary = colors.textSecondary
        shellConfig.accentContainer = colors.accentContainer
        shellConfig.textOnAccent = colors.textOnAccent
        shellConfig.surfaceVariant = colors.surfaceVariant
        kittyErrorColor = colors.kittyErrorColor
        kittyTertiaryColor = colors.kittyTertiaryColor
        kittySelectionTextColor = colors.kittySelectionTextColor
        kittyBackgroundColor = colors.kittyBackgroundColor

        if (shellConfig.syncNiriTheme)
            niriThemeTimer.restart()
        else {
            niriThemeTimer.stop()
            niriThemeRemover.running = true
        }
        kittyThemeTimer.restart()
    }

    function paletteScheme(profileName) {
        if (profileName === "faithful")
            return "faithful"
        if (profileName === "vibrant")
            return "vibrant"
        if (profileName === "monochrome")
            return "m3-monochrome"
        return "m3-tonal-spot"
    }

    function queueExtraction(path, force) {
        const profileName = shellConfig ? shellConfig.colorSchemeMode : "adaptive"
        const key = path + "|" + profileName
        if (!path || (!force && key === lastExtractionKey))
            return
        lastWallpaperPath = path
        lastExtractionKey = key
        extractionGeneration += 1
        pendingImagePath = path
        pendingProfile = profileName
        extractionPending = true
        if (generator.running)
            generator.running = false
        if (fallbackExtractor.running)
            fallbackExtractor.running = false
        startPendingExtraction()
    }

    function startPendingExtraction() {
        if (!extractionPending || generator.running || fallbackExtractor.running)
            return
        extractionPending = false
        generator.generation = extractionGeneration
        generator.profileName = pendingProfile
        generator.imagePath = pendingImagePath
        generator.command = [
            "noctalia", "theme", generator.imagePath,
            "--scheme", paletteScheme(generator.profileName),
            "--both", "--pure-black"
        ]
        generator.running = true
    }

    function startFallback(path, generation, profileName) {
        if (generation !== extractionGeneration)
            return
        fallbackExtractor.generation = generation
        fallbackExtractor.command = [
            "python3", String(Qt.resolvedUrl("color_extractor.py"))
                .replace(/^file:\/\//, ""),
            path, profileName
        ]
        fallbackExtractor.running = true
    }

    function acceptPalette(text, generation) {
        if (generation !== extractionGeneration)
            return false
        try {
            const palette = JSON.parse(text)
            if (!shellConfig || !shellConfig.isValidAdaptivePalette(palette)) {
                console.warn("ThemeService: generator returned an incomplete Material palette")
                return false
            }
            extractedPalette = palette
            adaptiveAccent = palette.dark.source_color
            adaptiveAccentSecondary = palette.dark.secondary
            acceptedGeneration = generation
            shellConfig.setAdaptivePalette(adaptiveAccent, adaptiveAccentSecondary, palette)
            applyPalette()
            return true
        } catch (error) {
            console.warn("ThemeService: could not parse generated Material palette:", error)
            return false
        }
    }

    function writeNiriTheme() {
        if (!shellConfig || !shellConfig.syncNiriTheme)
            return
        const active = palette.toHex(accent).replace("#", "")
        const inactive = palette.toHex(borderSubtle).replace("#", "")
        const config = "layout {\n    focus-ring {\n        width 2.5\n        active-color \"#" + active + "\"\n        inactive-color \"#" + inactive + "\"\n    }\n    border {\n        width 2.7\n        active-color \"#" + active + "\"\n        inactive-color \"#" + inactive + "\"\n    }\n}\n"
        niriThemeWriter.command = [
            "sh", "-c",
            "mkdir -p \"$HOME/.config/niri\" && tmp=\"$HOME/.config/niri/theme.kdl.tmp.$$\" && printf '%s' \"$1\" > \"$tmp\" && mv \"$tmp\" \"$HOME/.config/niri/theme.kdl\"",
            "theme-writer", config
        ]
        niriThemeWriter.running = true
    }

    function writeKittyTheme() {
        const terminalBackground = palette.colorFromHex(kittyBackgroundColor)
        const terminalAccent = palette.ensureContrast(accent, terminalBackground, 3)
        const terminalText = palette.ensureContrast(textPrimary, terminalBackground, 4.5)
        const terminalSecondaryText = palette.ensureContrast(textSecondary,
            terminalBackground, 4.5)
        const terminalSelectionBackground = palette.ensureContrast(accentContainer,
            terminalBackground, 3)
        const terminalSelectionText = palette.ensureContrast(
            palette.colorFromHex(kittySelectionTextColor), terminalSelectionBackground, 4.5)
        const ansiForeground = color =>
            palette.toHex(palette.ensureContrast(color, terminalBackground, 4.5))
        const error = palette.colorFromHex(kittyErrorColor)
        const tertiary = palette.colorFromHex(kittyTertiaryColor)
        const secondary = accentSecondary
        const primary = accent
        const mixedPrimaryTertiary = palette.mix(primary, tertiary, 0.5)
        const mixedSecondaryTertiary = palette.mix(secondary, tertiary, 0.5)
        const config = [
            "background " + kittyBackgroundColor,
            "foreground " + palette.toHex(terminalText),
            "selection_background " + palette.toHex(terminalSelectionBackground),
            "selection_foreground " + palette.toHex(terminalSelectionText),
            "cursor " + palette.toHex(terminalAccent),
            "cursor_text_color " + palette.toHex(palette.ensureContrast(textOnAccent,
                terminalAccent, 4.5)),
            "cursor_trail_color " + ansiForeground(accentSecondary),
            "url_color " + ansiForeground(accentSecondary),
            "active_border_color " + palette.toHex(terminalAccent),
            "inactive_border_color " + palette.toHex(palette.ensureContrast(borderSubtle,
                terminalBackground, 3)),
            "active_tab_background " + palette.toHex(terminalAccent),
            "active_tab_foreground " + palette.toHex(palette.ensureContrast(textOnAccent,
                terminalAccent, 4.5)),
            "inactive_tab_background " + palette.toHex(bgCard),
            "inactive_tab_foreground " + palette.toHex(terminalSecondaryText),
            "color0 " + palette.toHex(bgCard),
            "color1 " + ansiForeground(error),
            "color2 " + ansiForeground(tertiary),
            "color3 " + ansiForeground(secondary),
            "color4 " + ansiForeground(primary),
            "color5 " + ansiForeground(mixedPrimaryTertiary),
            "color6 " + ansiForeground(mixedSecondaryTertiary),
            "color7 " + ansiForeground(terminalSecondaryText),
            "color8 " + ansiForeground(borderSubtle),
            "color9 " + ansiForeground(palette.mix(error, terminalText, 0.18)),
            "color10 " + ansiForeground(palette.mix(tertiary, terminalText, 0.18)),
            "color11 " + ansiForeground(palette.mix(secondary, terminalText, 0.18)),
            "color12 " + ansiForeground(palette.mix(primary, terminalText, 0.18)),
            "color13 " + ansiForeground(palette.mix(mixedPrimaryTertiary, terminalText, 0.18)),
            "color14 " + ansiForeground(palette.mix(mixedSecondaryTertiary, terminalText, 0.18)),
            "color15 " + palette.toHex(terminalText)
        ].join("\n") + "\n"
        kittyThemeWriter.command = [
            "sh", "-c",
            "mkdir -p \"$HOME/.config/kitty\" && tmp=\"$HOME/.config/kitty/shell-propio-theme.conf.tmp.$$\" && printf '%s' \"$1\" > \"$tmp\" && mv -f \"$tmp\" \"$HOME/.config/kitty/shell-propio-theme.conf\"",
            "kitty-theme-writer", config
        ]
        kittyThemeWriter.running = true
    }

    Timer {
        id: niriThemeTimer
        interval: 380
        repeat: false
        onTriggered: root.writeNiriTheme()
    }

    Timer {
        id: kittyThemeTimer
        interval: 380
        repeat: false
        onTriggered: root.writeKittyTheme()
    }

    Process {
        id: generator
        property int generation: 0
        property string profileName: "adaptive"
        property string imagePath: ""
        stdout: StdioCollector {
            onStreamFinished: {
                root.acceptPalette(text.trim(), generator.generation)
            }
        }
        onExited: (exitCode, exitStatus) => {
            if (generator.generation !== root.extractionGeneration) {
                root.startPendingExtraction()
                return
            }
            if (exitCode !== 0 || root.acceptedGeneration !== generator.generation) {
                console.warn("ThemeService: Noctalia palette generation failed; using local fallback")
                root.startFallback(generator.imagePath, generator.generation,
                    generator.profileName)
            }
        }
    }

    Process {
        id: fallbackExtractor
        property int generation: 0
        stdout: StdioCollector {
            onStreamFinished: root.acceptPalette(text.trim(), fallbackExtractor.generation)
        }
        stderr: StdioCollector {
            onStreamFinished: {
                if (text.trim().length > 0)
                    console.warn("ThemeService fallback:", text.trim())
            }
        }
        onExited: (exitCode, exitStatus) => {
            if (fallbackExtractor.generation === root.extractionGeneration
                    && exitCode !== 0)
                console.warn("ThemeService: local wallpaper palette extraction failed with exit code",
                    exitCode)
            root.startPendingExtraction()
        }
    }

    Process {
        id: niriThemeWriter
        onExited: (exitCode, exitStatus) => {
            if (exitCode !== 0)
                console.warn("ThemeService: could not write ~/.config/niri/theme.kdl")
        }
    }

    Process {
        id: kittyThemeWriter
        onExited: (exitCode, exitStatus) => {
            if (exitCode !== 0)
                console.warn("ThemeService: could not write ~/.config/kitty/shell-propio-theme.conf")
        }
    }

    Process {
        id: niriThemeRemover
        command: ["sh", "-c", "rm -f -- \"$HOME/.config/niri/theme.kdl\""]
        onExited: (exitCode, exitStatus) => {
            if (exitCode !== 0)
                console.warn("ThemeService: could not remove generated Niri theme")
        }
    }

    Connections {
        target: root.wallpaperService
        function onPendingPathChanged() {
            if (root.wallpaperService)
                root.queueExtraction(root.wallpaperService.pendingPath, false)
        }
        function onCurrentPathChanged() {
            if (root.wallpaperService)
                root.queueExtraction(root.wallpaperService.currentPath, false)
        }
    }

    Connections {
        target: root.shellConfig
        function onSettingsChanged() {
            Qt.callLater(() => {
                const configuredAccent = root.shellConfig.adaptiveAccent
                const configuredSecondary = root.shellConfig.adaptiveAccentSecondary
                if (configuredAccent && configuredAccent !== root.adaptiveAccent)
                    root.adaptiveAccent = configuredAccent
                if (configuredSecondary && configuredSecondary !== root.adaptiveAccentSecondary)
                    root.adaptiveAccentSecondary = configuredSecondary
                const storedPalette = root.shellConfig.getSetting("adaptivePalette")
                const storedSignature = JSON.stringify(storedPalette || {})
                if (storedSignature !== root.lastStoredPaletteSignature) {
                    root.lastStoredPaletteSignature = storedSignature
                    if (root.shellConfig.isValidAdaptivePalette(storedPalette))
                        root.extractedPalette = storedPalette
                }
                const signature = root.paletteSettingsSignature()
                if (signature === root.lastPaletteSettings)
                    return
                root.lastPaletteSettings = signature
                const profileName = root.shellConfig.colorSchemeMode
                if (profileName !== root.lastObservedProfile) {
                    root.lastObservedProfile = profileName
                    if (root.wallpaperService && root.wallpaperService.currentPath)
                        root.queueExtraction(root.wallpaperService.currentPath, true)
                    else
                        root.applyPalette()
                } else {
                    root.applyPalette()
                }
            })
        }
    }
}
