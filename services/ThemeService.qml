import QtQuick
import Quickshell
import Quickshell.Io

Item {
    id: root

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

    function colorFromHex(value) {
        const hex = String(value || "").replace("#", "")
        if (hex.length !== 6)
            return Qt.rgba(0.796, 0.651, 0.969, 1)
        return Qt.rgba(parseInt(hex.slice(0, 2), 16) / 255,
                       parseInt(hex.slice(2, 4), 16) / 255,
                       parseInt(hex.slice(4, 6), 16) / 255, 1)
    }

    function toHex(color) {
        function byte(value) {
            return Math.max(0, Math.min(255, Math.round(value * 255))).toString(16).padStart(2, "0")
        }
        return "#" + byte(color.r) + byte(color.g) + byte(color.b)
    }

    function relativeLuminance(color) {
        function linear(channel) {
            return channel <= 0.04045
                ? channel / 12.92
                : Math.pow((channel + 0.055) / 1.055, 2.4)
        }
        return 0.2126 * linear(color.r)
            + 0.7152 * linear(color.g)
            + 0.0722 * linear(color.b)
    }

    function contrastRatio(first, second) {
        const firstLuminance = relativeLuminance(first)
        const secondLuminance = relativeLuminance(second)
        return (Math.max(firstLuminance, secondLuminance) + 0.05)
            / (Math.min(firstLuminance, secondLuminance) + 0.05)
    }

    function ensureContrast(foreground, background, minimum) {
        const target = minimum + 0.1
        if (contrastRatio(foreground, background) >= target)
            return foreground

        const black = colorFromHex("#000000")
        const white = colorFromHex("#ffffff")
        const targetLightness = contrastRatio(black, background)
            >= contrastRatio(white, background) ? 0 : 1
        const source = hsl(foreground)
        let passingLightness = targetLightness
        let failingLightness = source.l
        for (let i = 0; i < 16; i++) {
            const candidateLightness = (passingLightness + failingLightness) / 2
            const candidate = fromHsl(source.h, source.s, candidateLightness)
            if (contrastRatio(candidate, background) >= target)
                passingLightness = candidateLightness
            else
                failingLightness = candidateLightness
        }
        return fromHsl(source.h, source.s, passingLightness)
    }

    function hsl(color) {
        const max = Math.max(color.r, color.g, color.b)
        const min = Math.min(color.r, color.g, color.b)
        const delta = max - min
        let hue = 0
        let saturation = 0
        const lightness = (max + min) / 2
        if (delta !== 0) {
            saturation = delta / (1 - Math.abs(2 * lightness - 1))
            if (max === color.r)
                hue = ((color.g - color.b) / delta) % 6
            else if (max === color.g)
                hue = (color.b - color.r) / delta + 2
            else
                hue = (color.r - color.g) / delta + 4
            hue /= 6
            if (hue < 0)
                hue += 1
        }
        return { h: hue, s: saturation, l: lightness }
    }

    function fromHsl(hue, saturation, lightness) {
        const h = ((hue % 1) + 1) % 1
        const s = Math.max(0, Math.min(1, saturation))
        const l = Math.max(0, Math.min(1, lightness))
        const chroma = (1 - Math.abs(2 * l - 1)) * s
        const x = chroma * (1 - Math.abs((h * 6) % 2 - 1))
        const m = l - chroma / 2
        let r = 0, g = 0, b = 0
        if (h < 1 / 6) { r = chroma; g = x }
        else if (h < 2 / 6) { r = x; g = chroma }
        else if (h < 3 / 6) { g = chroma; b = x }
        else if (h < 4 / 6) { g = x; b = chroma }
        else if (h < 5 / 6) { r = x; b = chroma }
        else { r = chroma; b = x }
        return Qt.rgba(r + m, g + m, b + m, 1)
    }

    function mix(a, b, amount) {
        const t = Math.max(0, Math.min(1, amount))
        return Qt.rgba(a.r + (b.r - a.r) * t,
                       a.g + (b.g - a.g) * t,
                       a.b + (b.b - a.b) * t, 1)
    }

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

        const dark = shellConfig.themePolarity !== "light"
        const profileName = shellConfig.colorSchemeMode || "obsidian"
        const intensity = Math.max(0, Math.min(1, Number(shellConfig.surfaceTintIntensity)))
        const generatedVariant = extractedPalette
            && extractedPalette[dark ? "dark" : "light"]
        let variant = generatedVariant
        if (profileName === "monochrome" && generatedVariant) {
            const source = hsl(colorFromHex(generatedVariant.source_color || adaptiveAccent))
            const saturation = Math.max(0.16, Math.min(0.38, source.s * 0.42))
            const primary = fromHsl(source.h, saturation, dark ? 0.72 : 0.32)
            const secondary = fromHsl(source.h, saturation * 0.72, dark ? 0.78 : 0.38)
            const container = fromHsl(source.h, saturation * 0.62, dark ? 0.30 : 0.91)
            const surfaceTone = (lightness, satFactor) =>
                toHex(fromHsl(source.h, saturation * satFactor, lightness))
            const onPrimary = dark ? "#000000" : "#ffffff"
            variant = Object.assign({}, generatedVariant, {
                primary: toHex(primary),
                on_primary: onPrimary,
                primary_container: toHex(container),
                on_primary_container: dark ? "#f4f5fa" : "#181926",
                secondary: toHex(secondary),
                on_secondary: dark ? "#000000" : "#ffffff",
                secondary_container: toHex(fromHsl(source.h, saturation * 0.55,
                    dark ? 0.34 : 0.89)),
                on_secondary_container: dark ? "#f4f5fa" : "#181926",
                surface_variant: surfaceTone(dark ? 0.18 : 0.89, 0.13),
                surface_container: surfaceTone(dark ? 0.075 : 0.94, 0.12),
                surface_container_high: surfaceTone(dark ? 0.11 : 0.91, 0.14),
                outline: surfaceTone(dark ? 0.58 : 0.44, 0.18),
                outline_variant: surfaceTone(dark ? 0.29 : 0.77, 0.16),
                on_surface: dark ? "#f4f5fa" : "#181926",
                on_surface_variant: dark ? "#c4c7d4" : "#525565"
            })
        }
        const kittyError = variant && variant.error
            ? colorFromHex(variant.error) : colorFromHex(dark ? "#f38ba8" : "#b4233b")
        const kittyTertiary = variant && variant.tertiary
            ? colorFromHex(variant.tertiary) : colorFromHex(dark ? "#94e2d5" : "#28685f")
        const seededPrimary = variant && variant.primary
            ? colorFromHex(variant.primary) : colorFromHex(adaptiveAccent)
        const seededSecondary = variant && variant.secondary
            ? colorFromHex(variant.secondary) : colorFromHex(adaptiveAccentSecondary)
        const seedHsl = hsl(colorFromHex(adaptiveAccent))
        let accent = seededPrimary
        let accentSecondary = seededSecondary
        let accentContainer = variant && variant.primary_container
            ? colorFromHex(variant.primary_container) : mix(seededPrimary, colorFromHex("#000000"), 0.55)
        let textOnAccent = variant && variant.on_primary
            ? colorFromHex(variant.on_primary) : colorFromHex("#000000")
        let surfaceVariant = variant && variant.surface_variant
            ? colorFromHex(variant.surface_variant) : colorFromHex(dark ? "#171923" : "#e9eaf0")

        if (profileName === "obsidian") {
            const rawAccent = shellConfig.themeMode === "custom"
                ? colorFromHex(shellConfig.customAccent || "#cba6f7")
                : colorFromHex("#cba6f7")
            if (dark) {
                accent = rawAccent
                accentSecondary = colorFromHex("#94e2d5")
            } else {
                const rawHsl = hsl(rawAccent)
                accent = fromHsl(rawHsl.h, Math.max(0.45, Math.min(0.78, rawHsl.s)), 0.38)
                const secHsl = hsl(colorFromHex("#94e2d5"))
                accentSecondary = fromHsl(secHsl.h, Math.max(0.42, secHsl.s), 0.34)
            }
            accentContainer = mix(accent, colorFromHex(dark ? "#000000" : "#ffffff"), dark ? 0.72 : 0.82)
            surfaceVariant = colorFromHex(dark ? "#171923" : "#e9eaf0")
        } else if (!variant) {
            const primaryHsl = hsl(seededPrimary)
            const secondaryHsl = hsl(seededSecondary)
            if (profileName === "adaptive") {
                accent = fromHsl(primaryHsl.h, Math.max(0.50, Math.min(0.76, primaryHsl.s)),
                    dark ? 0.70 : 0.38)
                accentSecondary = fromHsl(secondaryHsl.h,
                    Math.max(0.42, Math.min(0.68, secondaryHsl.s)), dark ? 0.74 : 0.36)
            } else if (profileName === "vibrant") {
                accent = fromHsl(primaryHsl.h, Math.max(0.82, primaryHsl.s), dark ? 0.70 : 0.40)
                accentSecondary = fromHsl(secondaryHsl.h, Math.max(0.72, secondaryHsl.s),
                    dark ? 0.73 : 0.37)
            } else if (profileName === "monochrome") {
                accent = fromHsl(seedHsl.h, Math.max(0.20, Math.min(0.38, seedHsl.s)), dark ? 0.72 : 0.36)
                accentSecondary = fromHsl(seedHsl.h, Math.max(0.12, seedHsl.s * 0.65),
                    dark ? 0.60 : 0.48)
            }
        }

        const basePrimary = colorFromHex(dark ? "#000000" : "#f4f5f8")
        const baseCard = colorFromHex(dark ? "#0d0e14" : "#ffffff")
        const baseHover = colorFromHex(dark ? "#171923" : "#e9eaf0")
        const baseBorder = colorFromHex(dark ? "#1a1b26" : "#d7d9e2")
        let bgPrimary = basePrimary
        let bgCard = baseCard
        let bgHover = baseHover
        let border = baseBorder
        let textPrimary = colorFromHex(dark ? "#f4f5fa" : "#181926")
        let textSecondary = colorFromHex(dark ? "#c4c7d4" : "#525565")

        if (profileName !== "obsidian" && variant) {
            const rawSurface = colorFromHex(variant.surface || (dark ? "#000000" : "#f5f5fa"))
            const rawCard = colorFromHex(variant.surface_container || (dark ? "#11131b" : "#f1f2f7"))
            const rawHover = colorFromHex(variant.surface_container_high || (dark ? "#1b1d27" : "#e8e9ef"))
            const rawBorder = colorFromHex(variant.outline_variant || (dark ? "#333642" : "#c8cad5"))
            const tintMix = intensity
            bgPrimary = mix(basePrimary, rawSurface, tintMix * (dark ? 0.15 : 0.9))
            bgCard = mix(baseCard, rawCard, tintMix)
            bgHover = mix(baseHover, rawHover, tintMix)
            border = mix(baseBorder, rawBorder, tintMix)
            surfaceVariant = mix(colorFromHex(dark ? "#171923" : "#e9eaf0"),
                surfaceVariant, tintMix)
            textPrimary = colorFromHex(variant.on_surface || (dark ? "#f4f5fa" : "#181926"))
            textSecondary = colorFromHex(variant.on_surface_variant || (dark ? "#c4c7d4" : "#525565"))
        }

        accent = ensureContrast(accent, bgCard, 3)
        accentSecondary = ensureContrast(accentSecondary, bgCard, 3)
        accentContainer = ensureContrast(accentContainer, bgPrimary, 3)
        textPrimary = ensureContrast(textPrimary, bgCard, 4.5)
        textSecondary = ensureContrast(textSecondary, bgCard, 4.5)
        textOnAccent = ensureContrast(textOnAccent, accent, 4.5)
        const onAccentContainer = variant && variant.on_primary_container
            ? colorFromHex(variant.on_primary_container) : textOnAccent
        const textOnAccentContainer = ensureContrast(onAccentContainer,
            accentContainer, 4.5)
        const kittyBackground = mix(bgCard, accent, dark ? 0.12 : 0.05)

        shellConfig.accentColor = toHex(accent)
        shellConfig.accentSecondary = toHex(accentSecondary)
        shellConfig.bgPrimary = toHex(bgPrimary)
        shellConfig.bgCard = toHex(bgCard)
        shellConfig.bgHover = toHex(bgHover)
        shellConfig.borderSubtle = toHex(border)
        shellConfig.textPrimary = toHex(textPrimary)
        shellConfig.textSecondary = toHex(textSecondary)
        shellConfig.accentContainer = toHex(accentContainer)
        shellConfig.textOnAccent = toHex(textOnAccent)
        shellConfig.surfaceVariant = toHex(surfaceVariant)
        kittyErrorColor = toHex(ensureContrast(kittyError, bgPrimary, 4.5))
        kittyTertiaryColor = toHex(ensureContrast(kittyTertiary, bgPrimary, 4.5))
        kittySelectionTextColor = toHex(textOnAccentContainer)
        kittyBackgroundColor = toHex(kittyBackground)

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
        const active = toHex(accent).replace("#", "")
        const inactive = toHex(borderSubtle).replace("#", "")
        const config = "layout {\n    focus-ring {\n        width 2.5\n        active-color \"#" + active + "\"\n        inactive-color \"#" + inactive + "\"\n    }\n    border {\n        width 2.7\n        active-color \"#" + active + "\"\n        inactive-color \"#" + inactive + "\"\n    }\n}\n"
        niriThemeWriter.command = [
            "sh", "-c",
            "mkdir -p \"$HOME/.config/niri\" && tmp=\"$HOME/.config/niri/theme.kdl.tmp.$$\" && printf '%s' \"$1\" > \"$tmp\" && mv \"$tmp\" \"$HOME/.config/niri/theme.kdl\"",
            "theme-writer", config
        ]
        niriThemeWriter.running = true
    }

    function writeKittyTheme() {
        const terminalBackground = colorFromHex(kittyBackgroundColor)
        const terminalAccent = ensureContrast(accent, terminalBackground, 3)
        const terminalText = ensureContrast(textPrimary, terminalBackground, 4.5)
        const terminalSecondaryText = ensureContrast(textSecondary,
            terminalBackground, 4.5)
        const terminalSelectionBackground = ensureContrast(accentContainer,
            terminalBackground, 3)
        const terminalSelectionText = ensureContrast(
            colorFromHex(kittySelectionTextColor), terminalSelectionBackground, 4.5)
        const ansiForeground = color =>
            toHex(ensureContrast(color, terminalBackground, 4.5))
        const error = colorFromHex(kittyErrorColor)
        const tertiary = colorFromHex(kittyTertiaryColor)
        const secondary = accentSecondary
        const primary = accent
        const mixedPrimaryTertiary = mix(primary, tertiary, 0.5)
        const mixedSecondaryTertiary = mix(secondary, tertiary, 0.5)
        const config = [
            "background " + kittyBackgroundColor,
            "foreground " + toHex(terminalText),
            "selection_background " + toHex(terminalSelectionBackground),
            "selection_foreground " + toHex(terminalSelectionText),
            "cursor " + toHex(terminalAccent),
            "cursor_text_color " + toHex(ensureContrast(textOnAccent,
                terminalAccent, 4.5)),
            "cursor_trail_color " + ansiForeground(accentSecondary),
            "url_color " + ansiForeground(accentSecondary),
            "active_border_color " + toHex(terminalAccent),
            "inactive_border_color " + toHex(ensureContrast(borderSubtle,
                terminalBackground, 3)),
            "active_tab_background " + toHex(terminalAccent),
            "active_tab_foreground " + toHex(ensureContrast(textOnAccent,
                terminalAccent, 4.5)),
            "inactive_tab_background " + toHex(bgCard),
            "inactive_tab_foreground " + toHex(terminalSecondaryText),
            "color0 " + toHex(bgCard),
            "color1 " + ansiForeground(error),
            "color2 " + ansiForeground(tertiary),
            "color3 " + ansiForeground(secondary),
            "color4 " + ansiForeground(primary),
            "color5 " + ansiForeground(mixedPrimaryTertiary),
            "color6 " + ansiForeground(mixedSecondaryTertiary),
            "color7 " + ansiForeground(terminalSecondaryText),
            "color8 " + ansiForeground(borderSubtle),
            "color9 " + ansiForeground(mix(error, terminalText, 0.18)),
            "color10 " + ansiForeground(mix(tertiary, terminalText, 0.18)),
            "color11 " + ansiForeground(mix(secondary, terminalText, 0.18)),
            "color12 " + ansiForeground(mix(primary, terminalText, 0.18)),
            "color13 " + ansiForeground(mix(mixedPrimaryTertiary, terminalText, 0.18)),
            "color14 " + ansiForeground(mix(mixedSecondaryTertiary, terminalText, 0.18)),
            "color15 " + toHex(terminalText)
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
