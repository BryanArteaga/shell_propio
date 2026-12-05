import QtQuick
import QtQuick.Effects
import QtQuick.Layouts
import Quickshell
import Quickshell.Io
import Quickshell.Wayland
import "../services" as Services

PanelWindow {
    id: root

    property bool active: false
    property bool windowVisible: false
    property string queryText: ""
    property int selectedIndex: 0
    property int commandPage: 0
    property var shellConfig: null

    signal closeRequested()
    signal toggleRequested()
    signal settingsRequested()

    readonly property bool commandMode: /^\s*>/.test(root.queryText)
    readonly property string commandQuery: root.commandMode
        ? root.queryText.replace(/^\s*>/, "").trim().toLowerCase() : ""
    readonly property var commands: {
        if (root.commandPage === 0) {
            return [
                {
                    label: "Estilo Switcher",
                    description: "Presiona Enter para elegir un diseño",
                    openPage: 1,
                    icon: 0xf03e8
                },
                {
                    label: "Estilo Widgets",
                    description: "Elegir widgets del escritorio",
                    openPage: 2,
                    icon: 0xf03e8
                },
                {
                    label: "Tema colores",
                    description: "Elegir perfil de color",
                    openPage: 4,
                    icon: 0xf03e8
                },
                {
                    label: "Ajuste Wallpaper",
                    description: "Elegir cómo se encaja el wallpaper",
                    openPage: 3,
                    icon: 0xf03e8
                },
                {
                    label: "Configuración",
                    description: "Abrir el centro de control del shell",
                    action: "settings",
                    icon: 0xf0493
                }
            ];
        }
        if (root.commandPage === 2) {
            return [
                {
                    label: "Estilo Widgets: Depth Clock",
                    description: "Reloj con profundidad sobre el wallpaper",
                    style: "depth",
                    icon: 0xf03e8
                },
                {
                    label: "Estilo Widgets: Nothing OS",
                    description: "Widgets de puntos para reloj, sistema y música",
                    style: "nothing",
                    icon: 0xf03e8
                },
                {
                    label: "Estilo Widgets: Desactivados",
                    description: "Ocultar los widgets del escritorio",
                    style: "off",
                    icon: 0xf03e8
                }
            ];
        }
        if (root.commandPage === 3) {
            return [
                {
                    label: "Ajuste Wallpaper: Fill",
                    description: "Rellenar y recortar",
                    fitMode: "fill",
                    icon: 0xf03e8
                },
                {
                    label: "Ajuste Wallpaper: Fit",
                    description: "Contener sin recortar",
                    fitMode: "fit",
                    icon: 0xf03e8
                },
                {
                    label: "Ajuste Wallpaper: Stretch",
                    description: "Estirar a toda la pantalla",
                    fitMode: "stretch",
                    icon: 0xf03e8
                },
                {
                    label: "Ajuste Wallpaper: Center",
                    description: "Centrar sobre fondo negro",
                    fitMode: "center",
                    icon: 0xf03e8
                },
                {
                    label: "Ajuste Wallpaper: Tile",
                    description: "Repetir como mosaico",
                    fitMode: "tile",
                    icon: 0xf03e8
                }
            ];
        }
        if (root.commandPage === 4) {
            return [
                {
                    label: "Tema: Fiel al wallpaper",
                    description: "Colores dominantes sin armonización",
                    profile: "faithful",
                    icon: 0xf03e8
                },
                {
                    label: "Tema: Adaptativo",
                    description: "Material You equilibrado",
                    profile: "adaptive",
                    icon: 0xf03e8
                },
                {
                    label: "Tema: Vibrante",
                    description: "Acentos intensos del wallpaper",
                    profile: "vibrant",
                    icon: 0xf03e8
                },
                {
                    label: "Tema: Monocromático",
                    description: "Una sola tonalidad",
                    profile: "monochrome",
                    icon: 0xf03e8
                },
                {
                    label: "Tema: Obsidian clásico",
                    description: "Negro y acento lila",
                    profile: "obsidian",
                    icon: 0xf03e8
                }
            ];
        }
        return [
            {
                label: "Estilo Switcher: Tarjetas inclinadas",
                description: "Usar el diseño de tarjetas inclinadas",
                style: "hancore",
                icon: 0xf03e8
            },
            {
                label: "Estilo Switcher: Carrusel Clásico",
                description: "Usar el carrusel clásico de wallpapers",
                style: "carousel",
                icon: 0xf03e8
            },
            {
                label: "Estilo Switcher: Abanico de Cartas",
                description: "Usar el diseño de abanico de cartas",
                style: "fan",
                icon: 0xf03e8
            }
        ];
    }
    readonly property var filteredCommands: root.commands.filter(command =>
        root.commandQuery.length === 0
        || (command.label + " " + command.description).toLowerCase().includes(root.commandQuery))
    readonly property var applications: DesktopEntries.applications.values
    readonly property var filteredApplications: {
        if (root.commandMode)
            return [];
        const query = root.queryText.trim().toLowerCase();
        return (root.applications || []).filter(entry => {
            if (entry.noDisplay)
                return false;
            if (query.length === 0)
                return true;
            return [entry.name, entry.genericName, entry.comment]
                .filter(value => value)
                .join(" ")
                .toLowerCase()
                .includes(query);
        }).sort((a, b) => String(a.name || "").localeCompare(String(b.name || "")))
            .slice(0, Math.max(1,
                Number(root.shellConfig.getSetting("launcherMaxResults"))));
    }
    readonly property var filteredItems: root.commandMode
        ? root.filteredCommands.slice(0, Math.max(1,
            Number(root.shellConfig.getSetting("launcherMaxResults"))))
        : root.filteredApplications

    function activateSelection() {
        if (root.commandMode) {
            const command = root.filteredCommands[root.selectedIndex];
            if (!command)
                return;
            if (command.openPage !== undefined) {
                root.commandPage = command.openPage;
                root.selectedIndex = 0;
                return;
            }
            if (command.action === "settings") {
                root.closeRequested();
                root.settingsRequested();
                return;
            }
            if (!root.shellConfig) {
                console.warn("AppLauncher: ShellConfig is unavailable");
            } else if (root.commandPage === 2) {
                root.shellConfig.setWidgetsStyle(command.style);
            } else if (root.commandPage === 3) {
                root.shellConfig.setWallpaperFitMode(command.fitMode);
            } else if (root.commandPage === 4) {
                root.shellConfig.setSetting("colorSchemeMode", command.profile);
            } else {
                root.shellConfig.setWallpaperStyle(command.style);
            }
            root.closeRequested();
            return;
        }

        const entry = root.filteredApplications[root.selectedIndex];
        if (!entry)
            return;
        entry.execute();
        root.closeRequested();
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

    WlrLayershell.namespace: "shell-propio-apps"
    WlrLayershell.layer: WlrLayer.Overlay
    WlrLayershell.keyboardFocus: root.active
        ? WlrKeyboardFocus.Exclusive : WlrKeyboardFocus.None

    IpcHandler {
        target: "apps"
        function toggle(): void {
            root.toggleRequested();
        }
    }

    onActiveChanged: {
        if (root.active) {
            closeTimer.stop();
            root.windowVisible = true;
            root.queryText = "";
            searchInput.text = "";
            root.selectedIndex = 0;
            root.commandPage = 0;
            Qt.callLater(() => searchInput.forceActiveFocus());
        } else if (root.windowVisible) {
            searchInput.focus = false;
            closeTimer.restart();
        }
    }

    onQueryTextChanged: {
        if (searchInput && searchInput.text !== root.queryText)
            searchInput.text = root.queryText;
        root.selectedIndex = 0;
        if (!root.commandMode)
            root.commandPage = 0;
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
                duration: Services.ShellConfig.animationDuration(170)
            }
        }
    }

    MouseArea {
        anchors.fill: parent
        enabled: root.active
        onClicked: root.closeRequested()
    }

    Rectangle {
        id: panel
        width: Number(root.shellConfig.getSetting("launcherWidth"))
        height: Number(root.shellConfig.getSetting("launcherHeight"))
        radius: root.shellConfig.getSetting("radiusMode") === "compact" ? 16 : 22
        color: Services.ShellConfig.bgPrimary
        border.width: 1
        border.color: Services.ShellConfig.borderSubtle
        anchors.centerIn: parent
        opacity: root.active ? 1 : 0
        scale: root.active ? 1 : 0.95
        layer.enabled: true
        layer.smooth: true
        Behavior on opacity {
            NumberAnimation {
                duration: Services.ShellConfig.animationDuration(170)
                easing.type: Easing.OutCubic
            }
        }
        Behavior on scale {
            NumberAnimation {
                duration: Services.ShellConfig.animationDuration(170)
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

        Item {
            id: content
            anchors.fill: parent
            anchors.margins: 16
            focus: root.active
            Keys.priority: Keys.BeforeItem

            Keys.onPressed: event => {
                if (event.key === Qt.Key_Escape) {
                    root.closeRequested();
                    event.accepted = true;
                } else if ((event.key === Qt.Key_Backspace || event.key === Qt.Key_Left)
                        && root.commandMode && root.commandPage > 0) {
                    root.commandPage = 0;
                    root.selectedIndex = 0;
                    event.accepted = true;
                } else if (event.key === Qt.Key_Down) {
                    if (root.filteredItems.length > 0)
                        root.selectedIndex = (root.selectedIndex + 1)
                            % root.filteredItems.length;
                    event.accepted = true;
                } else if (event.key === Qt.Key_Up) {
                    const count = root.filteredItems.length;
                    if (count > 0)
                        root.selectedIndex = (root.selectedIndex - 1 + count) % count;
                    event.accepted = true;
                } else if (event.key === Qt.Key_Return || event.key === Qt.Key_Enter) {
                    root.activateSelection();
                    event.accepted = true;
                }
            }

            ColumnLayout {
                anchors.fill: parent
                spacing: 12

                Rectangle {
                    Layout.fillWidth: true
                    Layout.preferredHeight: 44
                    Layout.minimumHeight: 44
                    Layout.maximumHeight: 44
                    radius: 14
                    color: Services.ShellConfig.bgCard
                    border.width: 1
                    border.color: Services.ShellConfig.borderSubtle

                    RowLayout {
                        anchors.fill: parent
                        anchors.leftMargin: 13
                        anchors.rightMargin: 13
                        spacing: 10

                        Text {
                            text: root.commandMode
                                ? String.fromCodePoint(0xf120) : String.fromCodePoint(0xf002)
                            color: Services.ShellConfig.accentColor
                            font.family: "Symbols Nerd Font"
                            font.pixelSize: 16
                        }

                        Item {
                            Layout.fillWidth: true
                            Layout.fillHeight: true

                            TextInput {
                                id: searchInput
                                anchors.fill: parent
                                verticalAlignment: TextInput.AlignVCenter
                                color: Services.ShellConfig.textPrimary
                                selectionColor: Services.ShellConfig.accentColor
                                selectedTextColor: Services.ShellConfig.textOnPrimary
                                font.family: "Red Hat Text"
                                font.pixelSize: 13
                                text: root.queryText
                                selectByMouse: true
                                clip: true
                                onTextEdited: root.queryText = text
                            }

                            Text {
                                anchors.fill: parent
                                verticalAlignment: Text.AlignVCenter
                                text: "Buscar aplicaciones · > comandos"
                                color: Services.ShellConfig.textSecondary
                                font.family: "Red Hat Text"
                                font.pixelSize: 13
                                visible: searchInput.text.length === 0
                                enabled: false
                            }
                        }
                    }
                }

                Item {
                    Layout.fillWidth: true
                    Layout.fillHeight: true

                    Rectangle {
                        anchors.fill: parent
                        radius: 16
                        color: Services.ShellConfig.bgCard
                        border.width: 1
                        border.color: Services.ShellConfig.borderSubtle
                    }

                    ListView {
                        id: appList
                        anchors.fill: parent
                        anchors.margins: 8
                        clip: true
                        spacing: 3
                        model: root.filteredItems
                        currentIndex: root.selectedIndex
                        boundsBehavior: Flickable.StopAtBounds

                        delegate: Rectangle {
                            id: appRow
                            required property var modelData
                            required property int index
                            width: appList.width
                            height: 46
                            radius: 12
                            color: root.selectedIndex === appRow.index
                                ? Services.ShellConfig.bgHover : "transparent"

                            Rectangle {
                                width: 3
                                height: 28
                                radius: 2
                                color: Services.ShellConfig.accentColor
                                anchors.left: parent.left
                                anchors.verticalCenter: parent.verticalCenter
                                visible: root.selectedIndex === appRow.index
                            }

                            RowLayout {
                                anchors.fill: parent
                                anchors.leftMargin: 13
                                anchors.rightMargin: 12
                                spacing: 10

                                Item {
                                    Layout.preferredWidth: root.shellConfig.getSetting("launcherIcons") ? 28 : 0
                                    Layout.preferredHeight: root.shellConfig.getSetting("launcherIcons") ? 28 : 0
                                    visible: root.commandMode
                                        || Boolean(root.shellConfig.getSetting("launcherIcons"))

                                    Image {
                                        id: appIcon
                                        anchors.fill: parent
                                        source: !root.commandMode && appRow.modelData.icon
                                            ? Quickshell.iconPath(appRow.modelData.icon) : ""
                                        sourceSize: Qt.size(28, 28)
                                        fillMode: Image.PreserveAspectFit
                                        asynchronous: true
                                        visible: status === Image.Ready
                                    }

                                    Text {
                                        anchors.fill: parent
                                        horizontalAlignment: Text.AlignHCenter
                                        verticalAlignment: Text.AlignVCenter
                                        visible: root.commandMode
                                            || (appIcon.status !== Image.Ready
                                                && Boolean(root.shellConfig.getSetting("launcherIcons")))
                                        text: String.fromCodePoint(root.commandMode
                                            ? appRow.modelData.icon : 0xf02dc)
                                        color: Services.ShellConfig.accentColor
                                        font.family: "Symbols Nerd Font"
                                        font.pixelSize: 18
                                    }
                                }

                                ColumnLayout {
                                    Layout.fillWidth: true
                                    spacing: 1

                                    Text {
                                        Layout.fillWidth: true
                                        visible: root.commandMode
                                            || Boolean(root.shellConfig.getSetting("launcherDescriptions"))
                                        text: root.commandMode
                                            ? appRow.modelData.label
                                            : (appRow.modelData.name || "Aplicación")
                                        color: Services.ShellConfig.textPrimary
                                        font.family: "Red Hat Text"
                                        font.pixelSize: 12
                                        font.weight: Font.DemiBold
                                        elide: Text.ElideRight
                                    }

                                    Text {
                                        Layout.fillWidth: true
                                        text: root.commandMode
                                            ? appRow.modelData.description
                                            : (appRow.modelData.genericName
                                                || appRow.modelData.comment || "")
                                        color: Services.ShellConfig.textSecondary
                                        font.family: "Red Hat Text"
                                        font.pixelSize: 9
                                        elide: Text.ElideRight
                                    }
                                }
                            }

                            MouseArea {
                                anchors.fill: parent
                                hoverEnabled: true
                                cursorShape: Qt.PointingHandCursor
                                onEntered: root.selectedIndex = appRow.index
                                onClicked: {
                                    root.selectedIndex = appRow.index;
                                    root.activateSelection();
                                }
                            }
                        }
                    }

                    Text {
                        anchors.centerIn: parent
                        text: root.commandMode
                            ? "No se encontraron comandos" : "No se encontraron aplicaciones"
                        color: Services.ShellConfig.textSecondary
                        font.family: "Red Hat Text"
                        font.pixelSize: 12
                        visible: root.filteredItems.length === 0
                    }
                }
            }
        }
    }
}
