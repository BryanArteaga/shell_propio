import QtQuick
import QtQuick.Effects
import QtQuick.Layouts
import Quickshell
import Quickshell.Services.SystemTray as Sni
import Quickshell.Wayland
import "../../services" as Services
import "../settings" as SettingsComponents
import "../settings/SettingsDefinitions.js" as SettingsData

PanelWindow {
    id: root

    required property var shellConfig
    property var wallpaperService: null
    property var systemTray: null
    property var bluetoothService: null
    property var notificationService: null
    property var clipboardService: null
    property var osdService: null
    readonly property var trayEntries: (Sni.SystemTray.items.values || [])
        .filter(item => !(String(item.id || "") + " "
            + String(item.title || "")).toLowerCase().includes("ibus"))
    property bool active: false
    property bool windowVisible: false
    property string queryText: ""
    property string selectedCategory: "Apariencia y Colores"
    property int volumeValue: 0
    property int brightnessValue: 0

    readonly property var categories: SettingsData.categories
    readonly property var definitions: SettingsData.definitions

    signal closeRequested()
    signal toggleRequested()
    signal actionRequested(string action)
    signal widgetEditorRequested()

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

    readonly property var visibleDefinitions: SettingsData.visibleDefinitions(
        root.selectedCategory, root.queryText)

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
            settingsSidebar.clearSearch();
            Qt.callLater(() => settingsSidebar.focusSearch());
        } else if (root.windowVisible) {
            settingsSidebar.blurSearch();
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

                SettingsComponents.SettingsSidebar {
                    id: settingsSidebar
                    width: 220
                    height: parent.height
                    categories: root.categories
                    selectedCategory: root.selectedCategory
                    queryText: root.queryText
                    onCategorySelected: category => root.selectedCategory = category
                    onQueryEdited: query => root.queryText = query
                    onResetRequested: root.shellConfig.resetDefaults()
                }

                Column {
                    width: parent.width - settingsSidebar.width - parent.spacing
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

                        delegate: SettingsComponents.SettingRow {
                            width: settingsList.width
                            controller: root
                        }
                    }
                }
            }
        }
    }
}
