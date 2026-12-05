import QtQuick
import QtQuick.Effects
import QtQuick.Layouts
import Quickshell
import Quickshell.Wayland
import "../services" as Services

PanelWindow {
    id: root

    required property var shellConfig
    property var wallpaperService: null
    property var systemTray: null
    property var bluetoothService: null
    property var notificationService: null
    property var clipboardService: null
    property var osdService: null
    property bool active: false
    property bool windowVisible: false
    property string queryText: ""
    property string selectedCategory: "Apariencia y Colores"
    property int volumeValue: 0
    property int brightnessValue: 0

    signal closeRequested()
    signal toggleRequested()
    signal actionRequested(string action)
    signal widgetEditorRequested()

    readonly property var categories: [
        "Apariencia y Colores",
        "Barra Superior y Notch",
        "Wallpapers y Transiciones",
        "Widgets de Escritorio",
        "Launchers y Portapapeles",
        "Notificaciones y OSD",
        "Sistema, Energía y Atajos"
    ]

    readonly property var definitions: [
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

    function settingValue(definition) {
        if (definition.key === "hardwareVolume")
            return root.systemTray ? root.systemTray.volumePercent : root.volumeValue;
        if (definition.key === "hardwareBrightness")
            return root.systemTray ? root.systemTray.brightnessPercent : root.brightnessValue;
        if (definition.key === "hardwareWifi")
            return root.systemTray ? root.systemTray.wifiRadioEnabled : false;
        if (definition.key === "hardwareBluetooth")
            return root.bluetoothService ? root.bluetoothService.powered : false;
        return root.shellConfig ? root.shellConfig.getSetting(definition.key) : "";
    }

    function displayValue(definition) {
        const value = root.settingValue(definition);
        if (definition.type === "choice") {
            const option = definition.options.find(item => item.value === value);
            return option ? option.label : String(value);
        }
        if (definition.type === "range" || definition.type === "hardwareRange")
            return (definition.step < 1 ? Number(value).toFixed(2) : Math.round(value))
                + definition.unit;
        if (definition.type === "toggle" || definition.type === "hardwareToggle")
            return value ? "Activado" : "Desactivado";
        return String(value || "");
    }

    function setSetting(key, value) {
        if (root.shellConfig)
            root.shellConfig.setSetting(key, value);
    }

    function stepChoice(definition, direction) {
        const index = definition.options.findIndex(item =>
            item.value === root.settingValue(definition));
        const nextIndex = (index + direction + definition.options.length)
            % definition.options.length;
        root.setSetting(definition.key, definition.options[nextIndex].value);
    }

    function applyRange(definition, fraction) {
        const raw = definition.min
            + Math.max(0, Math.min(1, fraction)) * (definition.max - definition.min);
        const value = definition.min
            + Math.round((raw - definition.min) / definition.step) * definition.step;
        if (definition.type === "hardwareRange") {
            if (definition.key === "hardwareVolume" && root.systemTray)
                root.systemTray.setVolumePercent(value);
            else if (definition.key === "hardwareBrightness" && root.systemTray)
                root.systemTray.setBrightnessPercent(value);
            return;
        }
        root.setSetting(definition.key, Math.round(value * 100) / 100);
    }

    function runAction(action) {
        root.actionRequested(action);
    }

    readonly property var visibleDefinitions: {
        const query = root.queryText.trim().toLowerCase();
        return root.definitions.filter(definition => {
            if (query.length === 0)
                return definition.category === root.selectedCategory
                    && definition.key !== "themePolarity"
                    && definition.key !== "colorSchemeMode";
            return (definition.label + " " + definition.description + " "
                + definition.category).toLowerCase().includes(query);
        });
    }

    anchors {
        top: true
        bottom: true
        left: true
        right: true
    }
    color: "transparent"
    exclusionMode: ExclusionMode.Ignore
    visible: root.windowVisible

    WlrLayershell.namespace: "shell-propio-settings"
    WlrLayershell.layer: WlrLayer.Overlay
    WlrLayershell.keyboardFocus: root.active
        ? WlrKeyboardFocus.Exclusive : WlrKeyboardFocus.None

    onActiveChanged: {
        if (root.active) {
            closeTimer.stop();
            root.windowVisible = true;
            root.queryText = "";
            Qt.callLater(() => searchInput.forceActiveFocus());
        } else if (root.windowVisible) {
            searchInput.focus = false;
            closeTimer.restart();
        }
    }

    Timer {
        id: closeTimer
        interval: 170
        repeat: false
        onTriggered: {
            if (!root.active)
                root.windowVisible = false;
        }
    }

    Rectangle {
        anchors.fill: parent
        color: Qt.rgba(0, 0, 0,
            Number(root.shellConfig.getSetting("modalBackdropOpacity")))
        opacity: root.active ? 1 : 0
        Behavior on opacity {
            NumberAnimation {
                duration: root.shellConfig.getSetting("reducedMotion")
                    ? 0 : 170 * Number(root.shellConfig.getSetting("animationSpeed"))
                easing.type: Easing.OutCubic
            }
        }

        MouseArea {
            anchors.fill: parent
            enabled: root.active
            onClicked: root.closeRequested()
        }
    }

    Rectangle {
        id: panel
        width: 880
        height: 580
        radius: root.shellConfig.getSetting("radiusMode") === "compact" ? 16 : 24
        color: Services.ShellConfig.bgPrimary
        border.width: 1
        border.color: Services.ShellConfig.borderSubtle
        anchors.centerIn: parent
        opacity: root.active ? 1 : 0
        scale: root.active ? 1 : 0.96
        layer.enabled: true
        layer.smooth: true
        Behavior on opacity {
            NumberAnimation {
                duration: root.shellConfig.getSetting("reducedMotion")
                    ? 0 : 170 * Number(root.shellConfig.getSetting("animationSpeed"))
                easing.type: Easing.OutCubic
            }
        }
        Behavior on scale {
            NumberAnimation {
                duration: root.shellConfig.getSetting("reducedMotion")
                    ? 0 : 170 * Number(root.shellConfig.getSetting("animationSpeed"))
                easing.type: Easing.OutCubic
            }
        }

        Rectangle {
            id: shadowSource
            anchors.fill: parent
            radius: parent.radius
            color: Services.ShellConfig.bgPrimary
            visible: false
            layer.enabled: true
        }

        MultiEffect {
            anchors.fill: shadowSource
            source: shadowSource
            autoPaddingEnabled: true
            shadowEnabled: true
            shadowColor: "#cc000000"
            shadowBlur: 0.8
            shadowVerticalOffset: 8
            shadowHorizontalOffset: 0
        }

        MouseArea {
            anchors.fill: parent
            acceptedButtons: Qt.AllButtons
            onClicked: mouse => mouse.accepted = true
        }

        FocusScope {
            anchors.fill: parent
            anchors.margins: 16
            focus: root.active

            Keys.onEscapePressed: root.closeRequested()

            Row {
                anchors.fill: parent
                spacing: 16

                Rectangle {
                    id: sidebar
                    width: 220
                    height: parent.height
                    radius: 18
                    color: Services.ShellConfig.bgCard
                    border.width: 1
                    border.color: Services.ShellConfig.borderSubtle

                    Column {
                        anchors.fill: parent
                        anchors.margins: 14
                        spacing: 10

                        Text {
                            text: "Configuración"
                            color: Services.ShellConfig.textPrimary
                            font.family: "Red Hat Text"
                            font.pixelSize: 17
                            font.weight: Font.DemiBold
                        }

                        Rectangle {
                            width: parent.width
                            height: 38
                            radius: 12
                            color: Services.ShellConfig.bgPrimary
                            border.width: 1
                            border.color: Services.ShellConfig.borderSubtle

                            TextInput {
                                id: searchInput
                                anchors.fill: parent
                                anchors.leftMargin: 10
                                anchors.rightMargin: 8
                                verticalAlignment: TextInput.AlignVCenter
                                color: Services.ShellConfig.textPrimary
                                selectionColor: Services.ShellConfig.accentColor
                                font.family: "Red Hat Text"
                                font.pixelSize: 11
                                onTextEdited: root.queryText = text
                            }

                            Text {
                                anchors.fill: searchInput
                                anchors.leftMargin: 10
                                verticalAlignment: Text.AlignVCenter
                                text: "Buscar ajustes..."
                                color: Services.ShellConfig.textSecondary
                                font.family: "Red Hat Text"
                                font.pixelSize: 11
                                visible: searchInput.text.length === 0
                                    && !searchInput.activeFocus
                            }
                        }

                        Column {
                            width: parent.width
                            spacing: 3

                            Repeater {
                                model: root.categories

                                delegate: Rectangle {
                                    required property string modelData
                                    width: parent.width
                                    height: 36
                                    radius: 10
                                    color: root.selectedCategory === modelData
                                        ? Services.ShellConfig.accentWithAlpha(0.13)
                                        : "transparent"

                                    Text {
                                        anchors.fill: parent
                                        anchors.leftMargin: 10
                                        verticalAlignment: Text.AlignVCenter
                                        text: modelData
                                        color: root.selectedCategory === modelData
                                            ? Services.ShellConfig.accentColor : Services.ShellConfig.textSecondary
                                        font.family: "Red Hat Text"
                                        font.pixelSize: 10
                                        elide: Text.ElideRight
                                    }

                                    MouseArea {
                                        anchors.fill: parent
                                        onClicked: {
                                            root.selectedCategory = modelData;
                                            root.queryText = "";
                                            searchInput.text = "";
                                        }
                                    }
                                }
                            }
                        }

                        Item { width: 1; height: 1; Layout.fillHeight: true }

                        Rectangle {
                            width: parent.width
                            height: 38
                            radius: 12
                            color: resetMouse.containsMouse
                                ? Services.ShellConfig.accentWithAlpha(0.12) : Services.ShellConfig.bgPrimary
                            border.width: 1
                            border.color: Services.ShellConfig.borderSubtle

                            Text {
                                anchors.centerIn: parent
                                text: "Restaurar valores por defecto"
                                color: Services.ShellConfig.textPrimary
                                font.family: "Red Hat Text"
                                font.pixelSize: 10
                            }

                            MouseArea {
                                id: resetMouse
                                anchors.fill: parent
                                hoverEnabled: true
                                onClicked: root.shellConfig.resetDefaults()
                            }
                        }
                    }
                }

                Column {
                    width: parent.width - sidebar.width - parent.spacing
                    height: parent.height
                    spacing: 10

                    Text {
                        width: parent.width
                        height: 28
                        text: root.queryText.trim().length > 0
                            ? "Resultados de búsqueda"
                            : root.selectedCategory
                        color: Services.ShellConfig.textPrimary
                        font.family: "Red Hat Text"
                        font.pixelSize: 16
                        font.weight: Font.DemiBold
                        elide: Text.ElideRight
                    }

                    Row {
                        visible: root.selectedCategory === "Apariencia y Colores"
                            && root.queryText.trim().length === 0
                        width: parent.width
                        height: 34
                        spacing: 6

                        Repeater {
                            model: [
                                { value: "dark", label: "Modo oscuro" },
                                { value: "light", label: "Modo claro" }
                            ]

                            delegate: Rectangle {
                                required property var modelData
                                width: (parent.width - 6) / 2
                                height: 32
                                radius: 10
                                color: Services.ShellConfig.themePolarity === modelData.value
                                    ? Services.ShellConfig.accentWithAlpha(0.18)
                                    : Services.ShellConfig.bgCard
                                border.width: 1
                                border.color: Services.ShellConfig.themePolarity === modelData.value
                                    ? Services.ShellConfig.accentColor
                                    : Services.ShellConfig.borderSubtle

                                Text {
                                    anchors.centerIn: parent
                                    text: modelData.label
                                    color: Services.ShellConfig.themePolarity === modelData.value
                                        ? Services.ShellConfig.accentColor
                                        : Services.ShellConfig.textPrimary
                                    font.family: "Red Hat Text"
                                    font.pixelSize: 10
                                }
                                MouseArea {
                                    anchors.fill: parent
                                    onClicked: root.setSetting("themePolarity", modelData.value)
                                }
                            }
                        }
                    }

                    Flow {
                        visible: root.selectedCategory === "Apariencia y Colores"
                            && root.queryText.trim().length === 0
                        width: parent.width
                        height: 64
                        spacing: 6

                        Repeater {
                            model: [
                                { value: "faithful", label: "Fiel" },
                                { value: "adaptive", label: "Adaptativo" },
                                { value: "vibrant", label: "Vibrante" },
                                { value: "monochrome", label: "Mono" },
                                { value: "obsidian", label: "Obsidian" }
                            ]

                            delegate: Rectangle {
                                required property var modelData
                                width: (parent.width - 24) / 5
                                height: 56
                                radius: 11
                                color: Services.ShellConfig.colorSchemeMode === modelData.value
                                    ? Services.ShellConfig.accentWithAlpha(0.15)
                                    : Services.ShellConfig.bgCard
                                border.width: Services.ShellConfig.colorSchemeMode === modelData.value ? 2 : 1
                                border.color: Services.ShellConfig.colorSchemeMode === modelData.value
                                    ? Services.ShellConfig.accentColor
                                    : Services.ShellConfig.borderSubtle

                                Column {
                                    anchors.centerIn: parent
                                    spacing: 5
                                    Rectangle {
                                        anchors.horizontalCenter: parent.horizontalCenter
                                        width: 18
                                        height: 18
                                        radius: 9
                                        color: modelData.value === "obsidian"
                                            ? Services.ShellConfig.accentColor
                                            : Services.ShellConfig.accentSecondary
                                    }
                                    Text {
                                        anchors.horizontalCenter: parent.horizontalCenter
                                        text: modelData.label
                                        color: Services.ShellConfig.textPrimary
                                        font.family: "Red Hat Text"
                                        font.pixelSize: 8
                                    }
                                }
                                MouseArea {
                                    anchors.fill: parent
                                    onClicked: root.setSetting("colorSchemeMode", modelData.value)
                                }
                            }
                        }
                    }

                    Flow {
                        visible: root.selectedCategory === "Apariencia y Colores"
                            && root.queryText.trim().length === 0
                        width: parent.width
                        height: 142
                        spacing: 6

                        Repeater {
                            model: [
                                { label: "FONDO", color: Services.ShellConfig.bgPrimary },
                                { label: "TARJETA", color: Services.ShellConfig.bgCard },
                                { label: "HOVER", color: Services.ShellConfig.bgHover },
                                { label: "ACENTO", color: Services.ShellConfig.accentColor },
                                { label: "SECUNDARIO", color: Services.ShellConfig.accentSecondary },
                                { label: "CONTENEDOR", color: Services.ShellConfig.accentContainer },
                                { label: "SOBRE ACENTO", color: Services.ShellConfig.textOnAccent },
                                { label: "SUPERFICIE VAR.", color: Services.ShellConfig.surfaceVariant },
                                { label: "BORDE", color: Services.ShellConfig.borderSubtle },
                                { label: "TEXTO", color: Services.ShellConfig.textPrimary },
                                { label: "TEXTO SUAVE", color: Services.ShellConfig.textSecondary }
                            ]

                            delegate: Rectangle {
                                required property var modelData
                                width: (parent.width - 18) / 4
                                height: 42
                                radius: 10
                                color: Services.ShellConfig.bgCard
                                border.width: 1
                                border.color: Services.ShellConfig.borderSubtle

                                Rectangle {
                                    width: 18
                                    height: 18
                                    radius: 9
                                    color: modelData.color
                                    anchors {
                                        left: parent.left
                                        verticalCenter: parent.verticalCenter
                                        leftMargin: 8
                                    }
                                }

                                Text {
                                    anchors {
                                        left: parent.left
                                        right: parent.right
                                        verticalCenter: parent.verticalCenter
                                        leftMargin: 32
                                        rightMargin: 4
                                    }
                                    text: modelData.label
                                    color: Services.ShellConfig.textSecondary
                                    font.family: "Red Hat Mono"
                                    font.pixelSize: 8
                                    elide: Text.ElideRight
                                }
                                Text {
                                    anchors {
                                        left: parent.left
                                        right: parent.right
                                        bottom: parent.bottom
                                        leftMargin: 32
                                        rightMargin: 4
                                        bottomMargin: 4
                                    }
                                    text: String(modelData.color).toLowerCase()
                                    color: Services.ShellConfig.textPrimary
                                    font.family: "Red Hat Mono"
                                    font.pixelSize: 8
                                }
                            }
                        }
                    }

                    ListView {
                        id: settingsList
                        width: parent.width
                        height: parent.height - y
                        clip: true
                        spacing: 6
                        model: root.visibleDefinitions
                        boundsBehavior: Flickable.StopAtBounds

                        delegate: Rectangle {
                            id: settingRow
                            required property var modelData
                            width: settingsList.width
                            height: modelData.type === "info" ? 76 : 68
                            radius: 14
                            color: Services.ShellConfig.bgCard
                            border.width: 1
                            border.color: Services.ShellConfig.borderSubtle

                            Column {
                                anchors {
                                    left: parent.left
                                    right: parent.right
                                    verticalCenter: parent.verticalCenter
                                    leftMargin: 13
                                    rightMargin: 258
                                }
                                spacing: 3

                                Text {
                                    width: parent.width
                                    text: settingRow.modelData.label
                                    color: Services.ShellConfig.textPrimary
                                    font.family: "Red Hat Text"
                                    font.pixelSize: 11
                                    font.weight: Font.Medium
                                    elide: Text.ElideRight
                                }

                                Text {
                                    width: parent.width
                                    text: settingRow.modelData.description
                                    color: Services.ShellConfig.textSecondary
                                    font.family: "Red Hat Text"
                                    font.pixelSize: 9
                                    wrapMode: Text.WordWrap
                                    maximumLineCount: 2
                                    elide: Text.ElideRight
                                }
                            }

                            Item {
                                id: settingControl
                                width: 238
                                height: parent.height - 12
                                anchors {
                                    right: parent.right
                                    verticalCenter: parent.verticalCenter
                                    rightMargin: 10
                                }

                                Rectangle {
                                    id: toggleControl
                                    visible: settingRow.modelData.type === "toggle"
                                    width: 82
                                    height: 30
                                    radius: 15
                                    anchors.right: parent.right
                                    anchors.verticalCenter: parent.verticalCenter
                                    color: root.settingValue(settingRow.modelData)
                                        ? Services.ShellConfig.accentWithAlpha(0.2) : Services.ShellConfig.bgHover
                                    border.width: 1
                                    border.color: root.settingValue(settingRow.modelData)
                                        ? Services.ShellConfig.accentColor : Services.ShellConfig.borderSubtle

                                    Text {
                                        anchors.centerIn: parent
                                        text: root.settingValue(settingRow.modelData) ? "Activado" : "Desactivado"
                                        color: root.settingValue(settingRow.modelData)
                                            ? Services.ShellConfig.accentColor : Services.ShellConfig.textSecondary
                                        font.family: "Red Hat Text"
                                        font.pixelSize: 9
                                    }

                                    MouseArea {
                                        anchors.fill: parent
                                        onClicked: root.setSetting(settingRow.modelData.key,
                                            !root.settingValue(settingRow.modelData))
                                    }
                                }

                                Rectangle {
                                    id: choiceControl
                                    visible: settingRow.modelData.type === "choice"
                                    width: 228
                                    height: 32
                                    radius: 11
                                    anchors.right: parent.right
                                    anchors.verticalCenter: parent.verticalCenter
                                    color: Services.ShellConfig.bgPrimary
                                    border.width: 1
                                    border.color: Services.ShellConfig.borderSubtle

                                    Text {
                                        anchors {
                                            left: parent.left
                                            right: parent.right
                                            verticalCenter: parent.verticalCenter
                                            leftMargin: 12
                                            rightMargin: 12
                                        }
                                        horizontalAlignment: Text.AlignHCenter
                                        text: root.displayValue(settingRow.modelData)
                                        color: Services.ShellConfig.accentColor
                                        font.family: "Red Hat Text"
                                        font.pixelSize: 10
                                        elide: Text.ElideRight
                                    }

                                    MouseArea {
                                        anchors.fill: parent
                                        onClicked: root.stepChoice(settingRow.modelData, 1)
                                    }
                                }

                                Item {
                                    id: rangeControl
                                    visible: settingRow.modelData.type === "range"
                                        || settingRow.modelData.type === "hardwareRange"
                                    width: 228
                                    height: 38
                                    anchors.right: parent.right
                                    anchors.verticalCenter: parent.verticalCenter

                                    property real fraction: {
                                        const def = settingRow.modelData;
                                        const value = Number(root.settingValue(def));
                                        return Math.max(0, Math.min(1,
                                            (value - def.min) / (def.max - def.min)));
                                    }

                                    Text {
                                        anchors.right: parent.right
                                        anchors.top: parent.top
                                        text: root.displayValue(settingRow.modelData)
                                        color: Services.ShellConfig.textPrimary
                                        font.family: "Red Hat Mono"
                                        font.pixelSize: 9
                                    }

                                    Rectangle {
                                        id: rangeTrack
                                        anchors.left: parent.left
                                        anchors.right: parent.right
                                        anchors.bottom: parent.bottom
                                        height: 5
                                        radius: 3
                                        color: Services.ShellConfig.bgHover

                                        Rectangle {
                                            width: parent.width * rangeControl.fraction
                                            height: parent.height
                                            radius: 3
                                            color: Services.ShellConfig.accentColor
                                        }

                                        Rectangle {
                                            width: 13
                                            height: 13
                                            radius: 7
                                            x: Math.max(0, Math.min(parent.width - width,
                                                parent.width * rangeControl.fraction - width / 2))
                                            anchors.verticalCenter: parent.verticalCenter
                                            color: Services.ShellConfig.textPrimary
                                            border.width: 2
                                            border.color: Services.ShellConfig.accentColor
                                        }

                                        MouseArea {
                                            anchors.fill: parent
                                            onPressed: mouse => root.applyRange(
                                                settingRow.modelData, mouse.x / width)
                                            onPositionChanged: mouse => {
                                                if (pressed)
                                                    root.applyRange(settingRow.modelData,
                                                        mouse.x / width);
                                            }
                                        }
                                    }
                                }

                                Rectangle {
                                    id: textControl
                                    visible: settingRow.modelData.type === "text"
                                        || settingRow.modelData.type === "color"
                                    width: 228
                                    height: 32
                                    radius: 10
                                    anchors.right: parent.right
                                    anchors.verticalCenter: parent.verticalCenter
                                    color: Services.ShellConfig.bgPrimary
                                    border.width: 1
                                    border.color: Services.ShellConfig.borderSubtle

                                    TextInput {
                                        id: valueInput
                                        anchors.fill: parent
                                        anchors.leftMargin: 10
                                        anchors.rightMargin: 8
                                        verticalAlignment: TextInput.AlignVCenter
                                        color: settingRow.modelData.type === "color"
                                            ? Services.ShellConfig.accentColor : Services.ShellConfig.textPrimary
                                        selectionColor: Services.ShellConfig.accentColor
                                        font.family: "Red Hat Mono"
                                        font.pixelSize: 10
                                        text: root.displayValue(settingRow.modelData)
                                        onEditingFinished: {
                                            const value = text.trim();
                                            if (settingRow.modelData.type === "color"
                                                    && !/^#[0-9a-fA-F]{6}$/.test(value)) {
                                                text = root.displayValue(settingRow.modelData);
                                                console.warn("SettingsWindow: use #RRGGBB for custom color");
                                                return;
                                            }
                                            root.setSetting(settingRow.modelData.key, value);
                                        }
                                    }
                                }

                                Rectangle {
                                    id: actionControl
                                    visible: settingRow.modelData.type === "action"
                                    width: 116
                                    height: 32
                                    radius: 11
                                    anchors.right: parent.right
                                    anchors.verticalCenter: parent.verticalCenter
                                    color: actionMouse.containsMouse
                                        ? Services.ShellConfig.accentWithAlpha(0.17)
                                        : Services.ShellConfig.bgPrimary
                                    border.width: 1
                                    border.color: Services.ShellConfig.borderSubtle

                                    Text {
                                        anchors.centerIn: parent
                                        text: "Ejecutar"
                                        color: Services.ShellConfig.accentColor
                                        font.family: "Red Hat Text"
                                        font.pixelSize: 10
                                    }

                                    MouseArea {
                                        id: actionMouse
                                        anchors.fill: parent
                                        hoverEnabled: true
                                        onClicked: root.runAction(settingRow.modelData.key)
                                    }
                                }

                                Rectangle {
                                    visible: settingRow.modelData.type === "widgetEditor"
                                    width: 210
                                    height: 36
                                    radius: 12
                                    anchors.right: parent.right
                                    anchors.verticalCenter: parent.verticalCenter
                                    color: Services.ShellConfig.accentWithAlpha(0.18)
                                    border.width: 1
                                    border.color: Services.ShellConfig.accentColor

                                    Row {
                                        anchors.centerIn: parent
                                        spacing: 8

                                        Text {
                                            anchors.verticalCenter: parent.verticalCenter
                                            text: String.fromCodePoint(0xf00db)
                                            color: Services.ShellConfig.accentColor
                                            font.family: "Symbols Nerd Font"
                                            font.pixelSize: 15
                                        }

                                        Text {
                                            anchors.verticalCenter: parent.verticalCenter
                                            text: "Gestión de Widgets"
                                            color: Services.ShellConfig.accentColor
                                            font.family: "Red Hat Text"
                                            font.pixelSize: 10
                                            font.weight: Font.DemiBold
                                        }
                                    }

                                    MouseArea {
                                        anchors.fill: parent
                                        cursorShape: Qt.PointingHandCursor
                                        onClicked: root.widgetEditorRequested()
                                    }
                                }

                                Rectangle {
                                    visible: settingRow.modelData.type === "hardwareToggle"
                                    width: 82
                                    height: 30
                                    radius: 15
                                    anchors.right: parent.right
                                    anchors.verticalCenter: parent.verticalCenter
                                    color: root.settingValue(settingRow.modelData)
                                        ? Services.ShellConfig.accentWithAlpha(0.2) : Services.ShellConfig.bgHover
                                    border.width: 1
                                    border.color: Services.ShellConfig.borderSubtle

                                    Text {
                                        anchors.centerIn: parent
                                        text: root.displayValue(settingRow.modelData)
                                        color: Services.ShellConfig.textPrimary
                                        font.family: "Red Hat Text"
                                        font.pixelSize: 9
                                    }

                                    MouseArea {
                                        anchors.fill: parent
                                        onClicked: root.runAction(settingRow.modelData.key)
                                    }
                                }

                                Text {
                                    visible: settingRow.modelData.type === "info"
                                    anchors.fill: parent
                                    verticalAlignment: Text.AlignVCenter
                                    text: settingRow.modelData.description
                                    color: Services.ShellConfig.textSecondary
                                    font.family: "Red Hat Mono"
                                    font.pixelSize: 9
                                    wrapMode: Text.WordWrap
                                }
                            }
                        }
                    }
                }
            }
        }
    }
}
