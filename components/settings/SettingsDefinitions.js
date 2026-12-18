.pragma library

var categories = [
        "Apariencia y Colores",
        "Barra Superior y Notch",
        "Wallpapers y Transiciones",
        "Widgets de Escritorio",
        "Launchers y Portapapeles",
        "Notificaciones y OSD",
        "Sistema, Energía y Atajos"
    ]

var definitions = [
        { category: "Apariencia y Colores", key: "themePolarity", label: "Polaridad", description: "Modo oscuro o claro para todo el shell", type: "choice", options: [{ value: "dark", label: "Oscuro" }, { value: "light", label: "Claro" }] },
        { category: "Apariencia y Colores", key: "colorSchemeMode", label: "Perfil de color", description: "Cómo se construye la paleta desde el wallpaper", type: "choice", options: [{ value: "faithful", label: "Fiel al wallpaper" }, { value: "adaptive", label: "Adaptativo" }, { value: "vibrant", label: "Vibrante" }, { value: "monochrome", label: "Monocromático" }, { value: "obsidian", label: "Obsidian clásico" }] },
        { category: "Apariencia y Colores", key: "surfaceTintIntensity", label: "Intensidad del tinte", description: "Cuánto influye el wallpaper en las superficies", type: "range", min: 0, max: 1, step: 0.05, unit: "" },
        { category: "Apariencia y Colores", key: "syncNiriTheme", label: "Sincronizar bordes de Niri", description: "Escribir la paleta en ~/.config/niri/theme.kdl", type: "toggle" },
        { category: "Apariencia y Colores", key: "customAccent", label: "Color personalizado", description: "Hexadecimal de seis dígitos", type: "color" },
        { category: "Apariencia y Colores", key: "radiusMode", label: "Radios globales", description: "Radio de tarjetas y modales", type: "choice", options: [{ value: "compact", label: "Compacto · 16 px" }, { value: "standard", label: "Estándar · 24 px" }] },
        { category: "Apariencia y Colores", key: "modalBackdropOpacity", label: "Opacidad del fondo modal", description: "Oscurecimiento al abrir paneles", type: "range", min: 0, max: 0.85, step: 0.05, unit: "" },
        { category: "Apariencia y Colores", key: "animationSpeed", label: "Velocidad de animación", description: "0 desactiva; 0.7 acelera", type: "choice", options: [{ value: 0, label: "Sin animación" }, { value: 0.7, label: "Rápida · 0.7×" }, { value: 1, label: "Normal · 1×" }] },
        { category: "Apariencia y Colores", key: "reducedMotion", label: "Movimiento reducido", description: "Desactiva movimiento decorativo", type: "toggle" },
        { category: "Apariencia y Colores", key: "bootAnimationEnabled", label: "Animación de bienvenida", description: "Al iniciar Quickshell", type: "toggle" },
        { category: "Apariencia y Colores", key: "shutdownAnimationEnabled", label: "Animación de cierre", description: "Antes de cerrar sesión o apagar", type: "toggle" },

        { category: "Barra Superior y Notch", key: "barBehavior", label: "Comportamiento de la barra", description: "Smart por espacio de trabajo: se oculta con ventanas, se revela desde el borde y permanece visible en Overview", type: "choice", options: [{ value: "show", label: "Mostrar barra" }, { value: "hidden", label: "Ocultar barra" }, { value: "smart", label: "Smart" }] },
        { category: "Barra Superior y Notch", key: "systemTrayCard", label: "Bandeja y Apps en Segundo Plano", description: "Aplicaciones que solicitaron permanecer en la bandeja del sistema", type: "trayCard" },
        { category: "Barra Superior y Notch", key: "reserveBarSpace", label: "Dejar espacio para la barra", description: "En Smart mantiene el hueco aun cuando la barra se oculta; apagado permite ocuparlo", type: "toggle" },
        { category: "Barra Superior y Notch", key: "barPosition", label: "Posición de la barra", description: "Borde superior o inferior", type: "choice", options: [{ value: "top", label: "Arriba" }, { value: "bottom", label: "Abajo" }] },
        { category: "Barra Superior y Notch", key: "barHeight", label: "Altura de barra", description: "Altura visible en píxeles", type: "range", min: 32, max: 44, step: 1, unit: "px" },
        { category: "Barra Superior y Notch", key: "barMargin", label: "Margen exterior", description: "Separación lateral de la pantalla", type: "range", min: 0, max: 40, step: 1, unit: "px" },
        { category: "Barra Superior y Notch", key: "notchOpenMode", label: "Apertura del notch", description: "Hover o clic", type: "choice", options: [{ value: "hover", label: "Hover" }, { value: "click", label: "Solo clic" }] },
        { category: "Barra Superior y Notch", key: "notchOpenDelay", label: "Retardo de apertura", description: "Espera antes de expandir", type: "range", min: 0, max: 700, step: 25, unit: "ms" },
        { category: "Barra Superior y Notch", key: "notchCloseDelay", label: "Retardo de cierre", description: "Espera antes de contraer", type: "range", min: 0, max: 1000, step: 25, unit: "ms" },
        { category: "Barra Superior y Notch", key: "notchDefaultTab", label: "Pestaña por defecto", description: "Primera pestaña al abrir", type: "choice", options: [{ value: "dashboard", label: "Dashboard" }, { value: "media", label: "Media" }, { value: "system", label: "Sistema" }] },
        { category: "Barra Superior y Notch", key: "notchShowProgress", label: "Progreso multimedia", description: "Mostrar indicadores de progreso", type: "toggle" },
        { category: "Barra Superior y Notch", key: "showWorkspaces", label: "Espacios de trabajo", description: "Píldora de workspaces", type: "toggle" },
        { category: "Barra Superior y Notch", key: "showClock", label: "Reloj y fecha", description: "Reloj compacto de la barra", type: "toggle" },
        { category: "Barra Superior y Notch", key: "showCompactMedia", label: "Reproductor compacto", description: "Estado multimedia en el notch", type: "toggle" },
        { category: "Barra Superior y Notch", key: "showNotifications", label: "Notificaciones", description: "Campana y contador", type: "toggle" },
        { category: "Barra Superior y Notch", key: "showKeyboardLayout", label: "Distribución de teclado", description: "Indicador ES / EN", type: "toggle" },
        { category: "Barra Superior y Notch", key: "showSettingsButton", label: "Botón de ajustes", description: "Engranaje en la barra", type: "toggle" },
        { category: "Barra Superior y Notch", key: "showBrightness", label: "Brillo", description: "Píldora de iluminación", type: "toggle" },
        { category: "Barra Superior y Notch", key: "showVolume", label: "Volumen", description: "Píldora de audio", type: "toggle" },
        { category: "Barra Superior y Notch", key: "showWifi", label: "Wi-Fi", description: "Píldora de red", type: "toggle" },
        { category: "Barra Superior y Notch", key: "showBluetooth", label: "Bluetooth", description: "Píldora Bluetooth", type: "toggle" },
        { category: "Barra Superior y Notch", key: "hideBluetoothWhenOff", label: "Ocultar Bluetooth apagado", description: "Esconder la píldora al apagar el adaptador", type: "toggle" },
        { category: "Barra Superior y Notch", key: "showBattery", label: "Batería", description: "Ocultar cuando no hay batería", type: "toggle" },

        { category: "Wallpapers y Transiciones", key: "wallpaperDirectory", label: "Carpeta de wallpapers", description: "Directorio de imágenes", type: "text" },
        { category: "Wallpapers y Transiciones", key: "wallpaperStyle", label: "Estilo del switcher", description: "Diseño de navegación", type: "choice", options: [{ value: "hancore", label: "HANCORE" }, { value: "fan", label: "Abanico" }, { value: "carousel", label: "Carrusel" }] },
        { category: "Wallpapers y Transiciones", key: "wallpaperFitMode", label: "Ajuste de imagen", description: "Cómo encajar el fondo", type: "choice", options: [{ value: "fill", label: "Recorte" }, { value: "fit", label: "Ajuste" }, { value: "stretch", label: "Extensión" }, { value: "center", label: "Centro" }, { value: "tile", label: "Mosaico" }] },
        { category: "Wallpapers y Transiciones", key: "transitionEffect", label: "Efecto de transición", description: "Al aplicar un wallpaper", type: "choice", options: [{ value: "zoom", label: "Onda / Zoom" }, { value: "fade", label: "Fundido" }, { value: "none", label: "Sin transición" }] },
        { category: "Wallpapers y Transiciones", key: "transitionDuration", label: "Duración de transición", description: "Tiempo de animación", type: "range", min: 200, max: 1000, step: 50, unit: "ms" },
        { category: "Wallpapers y Transiciones", key: "autoRotateWallpapers", label: "Rotación automática", description: "Cambiar fondo periódicamente", type: "toggle" },
        { category: "Wallpapers y Transiciones", key: "autoRotateMinutes", label: "Intervalo de rotación", description: "Tiempo entre wallpapers", type: "range", min: 5, max: 180, step: 5, unit: "min" },
        { category: "Wallpapers y Transiciones", key: "actionRescanWallpapers", label: "Reescanear carpeta", description: "Actualizar la lista de fondos", type: "action" },
        { category: "Wallpapers y Transiciones", key: "actionTestSwitcher", label: "Probar switcher", description: "Abrir el selector de wallpapers", type: "action" },

        { category: "Widgets de Escritorio", key: "widgetsStyle", label: "Modo de widgets", description: "Estilo del escritorio", type: "choice", options: [{ value: "depth", label: "Depth Clock" }, { value: "nothing", label: "Nothing OS" }, { value: "off", label: "Desactivados" }] },
        { category: "Widgets de Escritorio", key: "widgetEditor", label: "Gestión de Widgets", description: "Organizar, añadir y ajustar widgets en el escritorio", type: "widgetEditor" },
        { category: "Widgets de Escritorio", key: "depthClock24h", label: "Reloj de 24 horas", description: "Desactivado usa formato de 12 h", type: "toggle" },
        { category: "Widgets de Escritorio", key: "depthShowSeconds", label: "Mostrar segundos", description: "Añadir segundos al reloj", type: "toggle" },
        { category: "Widgets de Escritorio", key: "depthClockY", label: "Posición vertical", description: "Porcentaje desde la parte superior", type: "range", min: 5, max: 40, step: 1, unit: "%" },
        { category: "Widgets de Escritorio", key: "depthClockFontSize", label: "Tamaño del reloj", description: "Tamaño de fuente en píxeles", type: "range", min: 64, max: 200, step: 4, unit: "px" },
        { category: "Widgets de Escritorio", key: "actionClearMasks", label: "Limpiar caché de máscaras", description: "Eliminar recortes Depth guardados", type: "action" },
        { category: "Widgets de Escritorio", key: "nothingClockEnabled", label: "Reloj Dot-Matrix", description: "Mostrar reloj y fecha", type: "toggle" },
        { category: "Widgets de Escritorio", key: "nothingClockShowBackground", label: "Fondo del reloj Dot-Matrix", description: "Desactivado por defecto para un reloj flotante", type: "toggle" },
        { category: "Widgets de Escritorio", key: "nothingMetricsEnabled", label: "Matriz LED de sistema", description: "Mostrar CPU, RAM y batería", type: "toggle" },
        { category: "Widgets de Escritorio", key: "nothingMediaEnabled", label: "Cápsula multimedia", description: "Mostrar canción y progreso", type: "toggle" },
        { category: "Widgets de Escritorio", key: "widgetMargin", label: "Margen de widgets", description: "Separación del borde", type: "range", min: 16, max: 96, step: 4, unit: "px" },
        { category: "Widgets de Escritorio", key: "weatherLocation", label: "Ubicación del clima", description: "Ciudad, coordenadas o auto:ip para wttr.in", type: "text" },

        { category: "Launchers y Portapapeles", key: "launcherWidth", label: "Ancho del AppLauncher", description: "Tamaño de la ventana", type: "range", min: 420, max: 820, step: 20, unit: "px" },
        { category: "Launchers y Portapapeles", key: "launcherHeight", label: "Alto del AppLauncher", description: "Tamaño de la ventana", type: "range", min: 320, max: 680, step: 20, unit: "px" },
        { category: "Launchers y Portapapeles", key: "launcherDescriptions", label: "Descripciones de apps", description: "Mostrar texto secundario", type: "toggle" },
        { category: "Launchers y Portapapeles", key: "launcherIcons", label: "Iconos de apps", description: "Mostrar iconos en resultados", type: "toggle" },
        { category: "Launchers y Portapapeles", key: "launcherMaxResults", label: "Resultados visibles", description: "Cantidad máxima en pantalla", type: "range", min: 4, max: 16, step: 1, unit: "" },
        { category: "Launchers y Portapapeles", key: "clipboardMaxEntries", label: "Entradas de portapapeles", description: "Máximo de elementos visibles", type: "range", min: 10, max: 100, step: 5, unit: "" },
        { category: "Launchers y Portapapeles", key: "clipboardImageLabels", label: "Etiquetas de imagen", description: "Identificar elementos gráficos", type: "toggle" },
        { category: "Launchers y Portapapeles", key: "actionClearClipboard", label: "Vaciar historial", description: "Ejecuta cliphist wipe", type: "action" },

        { category: "Notificaciones y OSD", key: "notificationPosition", label: "Posición de notificaciones", description: "Esquina o centro superior", type: "choice", options: [{ value: "top-right", label: "Arriba derecha" }, { value: "top-center", label: "Arriba centro" }, { value: "bottom-right", label: "Abajo derecha" }] },
        { category: "Notificaciones y OSD", key: "notificationTimeout", label: "Duración de notificación", description: "Auto-ocultar después de", type: "range", min: 2, max: 10, step: 1, unit: "s" },
        { category: "Notificaciones y OSD", key: "notificationsDnd", label: "No molestar", description: "Ocultar popups nuevos", type: "toggle" },
        { category: "Notificaciones y OSD", key: "actionClearNotifications", label: "Borrar historial", description: "Vaciar historial de notificaciones", type: "action" },
        { category: "Notificaciones y OSD", key: "osdEnabled", label: "OSD de volumen y brillo", description: "Mostrar indicador al cambiar", type: "toggle" },
        { category: "Notificaciones y OSD", key: "osdPosition", label: "Posición del OSD", description: "Ubicación del indicador", type: "choice", options: [{ value: "bottom-center", label: "Abajo centro" }, { value: "top-center", label: "Arriba centro" }, { value: "right-center", label: "Derecha centro" }] },
        { category: "Notificaciones y OSD", key: "osdTimeout", label: "Duración del OSD", description: "Tiempo visible", type: "range", min: 500, max: 4000, step: 100, unit: "ms" },
        { category: "Notificaciones y OSD", key: "volumeLimit", label: "Límite máximo de volumen", description: "Amplificación de PipeWire", type: "choice", options: [{ value: 100, label: "100%" }, { value: 150, label: "150%" }] },

        { category: "Sistema, Energía y Atajos", key: "hardwareVolume", label: "Volumen del sistema", description: "Control directo con wpctl", type: "hardwareRange", min: 0, max: 150, step: 1, unit: "%" },
        { category: "Sistema, Energía y Atajos", key: "hardwareBrightness", label: "Brillo de pantalla", description: "Control directo con brightnessctl", type: "hardwareRange", min: 0, max: 100, step: 1, unit: "%" },
        { category: "Sistema, Energía y Atajos", key: "hardwareWifi", label: "Wi-Fi", description: "Alternar radio con nmcli", type: "hardwareToggle" },
        { category: "Sistema, Energía y Atajos", key: "hardwareBluetooth", label: "Bluetooth", description: "Alternar adaptador", type: "hardwareToggle" },
        { category: "Sistema, Energía y Atajos", key: "systemMetricsInterval", label: "Intervalo de métricas", description: "Frecuencia de actualización", type: "range", min: 1000, max: 5000, step: 500, unit: "ms" },
        { category: "Sistema, Energía y Atajos", key: "lockTimeout", label: "Bloqueo automático", description: "Tiempo de swayidle", type: "range", min: 60, max: 1800, step: 30, unit: "s" },
        { category: "Sistema, Energía y Atajos", key: "monitorOffTimeout", label: "Apagado de pantallas", description: "Tiempo después del bloqueo", type: "range", min: 120, max: 3600, step: 60, unit: "s" },
        { category: "Sistema, Energía y Atajos", key: "actionTestLock", label: "Probar LockScreen", description: "Bloquear la sesión ahora", type: "action" },
        { category: "Sistema, Energía y Atajos", key: "actionReloadShell", label: "Recargar Quickshell", description: "Aplicar cambios QML", type: "action" },
        { category: "Sistema, Energía y Atajos", key: "actionShowShortcuts", label: "Atajos activos", description: "Mod+W Overview · Mod+Comma ajustes · Mod+Ctrl+W siguiente fondo · Mod+Escape energía · Super+L bloqueo · XF86Audio volumen y medios", type: "info" }
    ]

function sectionFor(definition) {
    const key = definition.key;
    switch (definition.category) {
    case "Apariencia y Colores":
        return ["themePolarity", "colorSchemeMode", "surfaceTintIntensity",
            "syncNiriTheme", "customAccent"].includes(key)
            ? "Paleta y polaridad" : "Superficies y movimiento";
    case "Barra Superior y Notch":
        if (definition.type === "trayCard")
            return "Apps en segundo plano";
        if (["barBehavior", "reserveBarSpace", "barPosition", "barHeight",
                "barMargin"].includes(key))
            return "Comportamiento y espacio";
        if (key.startsWith("notch"))
            return "Notch y multimedia";
        return "Módulos de barra";
    case "Wallpapers y Transiciones":
        return ["wallpaperDirectory", "actionRescanWallpapers"].includes(key)
            ? "Biblioteca de wallpapers" : "Presentación y transiciones";
    case "Widgets de Escritorio":
        if (["widgetsStyle", "widgetEditor", "widgetMargin"].includes(key))
            return "Disposición del escritorio";
        if (key.startsWith("depth"))
            return "Depth Clock";
        if (key === "weatherLocation")
            return "Clima";
        return "Widgets Nothing OS";
    case "Launchers y Portapapeles":
        return key.startsWith("launcher") ? "AppLauncher" : "Portapapeles";
    case "Notificaciones y OSD":
        return key.startsWith("notification") || key === "notificationsDnd"
            || key === "actionClearNotifications"
            ? "Notificaciones" : "OSD de volumen y brillo";
    case "Sistema, Energía y Atajos":
        if (key.startsWith("hardware"))
            return "Controles de hardware";
        if (key === "lockTimeout" || key === "monitorOffTimeout"
                || key === "actionTestLock")
            return "Energía y bloqueo";
        return "Métricas y atajos";
    default:
        return definition.category;
    }
}

function sectionIcon(section) {
    const icons = {
        "Paleta y polaridad": 0xf53f,
        "Superficies y movimiento": 0xf013,
        "Comportamiento y espacio": 0xf1de,
        "Apps en segundo plano": 0xf00a,
        "Notch y multimedia": 0xf001,
        "Módulos de barra": 0xf085,
        "Biblioteca de wallpapers": 0xf03e,
        "Presentación y transiciones": 0xf04b,
        "Disposición del escritorio": 0xf00a,
        "Depth Clock": 0xf017,
        "Widgets Nothing OS": 0xf247,
        "Clima": 0xf0c2,
        "AppLauncher": 0xf002,
        "Portapapeles": 0xf0ea,
        "Notificaciones": 0xf0f3,
        "OSD de volumen y brillo": 0xf028,
        "Controles de hardware": 0xf2db,
        "Energía y bloqueo": 0xf011,
        "Métricas y atajos": 0xf0ad
    };
    return String.fromCodePoint(icons[section] || 0xf013);
}

function visibleDefinitions(selectedCategory, queryText) {
    const query = queryText.trim().toLowerCase();
    const filtered = definitions.filter(definition => {
        if (query.length === 0)
            return definition.category === selectedCategory
                && definition.key !== "themePolarity"
                && definition.key !== "colorSchemeMode";
        return (definition.label + " " + definition.description + " "
            + definition.category).toLowerCase().includes(query);
    });
    const result = [];
    let previousSection = "";
    for (const definition of filtered) {
        const section = sectionFor(definition);
        if (section !== previousSection) {
            result.push({
                key: "section:" + definition.category + ":" + section,
                type: "sectionHeader",
                label: section,
                description: "",
                icon: sectionIcon(section)
            });
            previousSection = section;
        }
        result.push(definition);
    }
    return result;
}
