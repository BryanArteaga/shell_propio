import QtQuick
import QtQuick.Layouts
import Quickshell
import "../../services/launcher/LauncherCommands.js" as LauncherCommands
import "../../services" as Services

Item {
    id: root

    required property var shellConfig
    property bool active: false
    property string queryText: ""
    property int selectedIndex: 0
    property int commandPage: 0
    property bool mouseSelectionEnabled: true
    property real wheelAccumulator: 0

    signal closeRequested()
    signal settingsRequested()

    readonly property bool commandMode: /^\s*>/.test(root.queryText)
    readonly property string commandQuery: root.commandMode
        ? root.queryText.replace(/^\s*>/, "").trim().toLowerCase() : ""
    readonly property var commands: LauncherCommands.forPage(root.commandPage)
    readonly property var filteredCommands: root.commands.filter(command =>
        root.commandQuery.length === 0
        || (command.label + " " + command.description)
            .toLowerCase().includes(root.commandQuery))
    readonly property var applications: DesktopEntries.applications.values || []
    readonly property var filteredApplications: {
        if (root.commandMode)
            return [];
        const query = root.queryText.trim().toLowerCase();
        return root.applications.filter(entry => {
            if (entry.noDisplay)
                return false;
            if (query.length === 0)
                return true;
            return [entry.name, entry.genericName, entry.comment]
                .filter(value => value)
                .join(" ")
                .toLowerCase()
                .includes(query);
        }).sort((a, b) => String(a.name || "").localeCompare(String(b.name || "")));
    }
    readonly property var filteredItems: root.commandMode
        ? root.filteredCommands : root.filteredApplications

    function launch(index) {
        const entry = root.filteredApplications[index];
        if (!entry)
            return;
        entry.execute();
        root.closeRequested();
    }

    function activateSelection() {
        if (!root.commandMode) {
            root.launch(root.selectedIndex);
            return;
        }

        const command = root.filteredCommands[root.selectedIndex];
        if (!command)
            return;
        if (command.openPage !== undefined) {
            root.commandPage = command.openPage;
            root.selectedIndex = 0;
            appList.positionViewAtIndex(0, ListView.Beginning);
            return;
        }
        if (command.action === "settings") {
            root.closeRequested();
            root.settingsRequested();
            return;
        }
        if (!root.shellConfig) {
            console.warn("NotchAppsView: ShellConfig is unavailable");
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
    }

    function moveSelection(direction, steps) {
        const count = root.filteredItems.length;
        if (count === 0)
            return;
        root.selectedIndex = ((root.selectedIndex + direction * steps) % count + count) % count;
        appList.positionViewAtIndex(root.selectedIndex, ListView.Contain);
    }

    onActiveChanged: {
        if (root.active) {
            root.queryText = "";
            root.selectedIndex = 0;
            root.commandPage = 0;
            root.mouseSelectionEnabled = true;
            root.wheelAccumulator = 0;
            Qt.callLater(() => searchInput.forceActiveFocus());
        } else {
            searchInput.focus = false;
        }
    }

    onQueryTextChanged: {
        root.selectedIndex = 0;
        if (!root.commandMode)
            root.commandPage = 0;
    }

    ColumnLayout {
        anchors.fill: parent
        spacing: 8

        RowLayout {
            Layout.fillWidth: true
            Layout.preferredHeight: 34
            spacing: 8

            Text {
                text: root.commandMode ? "Comandos" : "Aplicaciones"
                color: Services.ShellConfig.textPrimary
                font.family: "Red Hat Text"
                font.pixelSize: 13
                font.weight: Font.DemiBold
            }

            Item { Layout.fillWidth: true }

            Text {
                text: root.filteredItems.length
                    + (root.commandMode ? " comandos" : " resultados")
                color: Services.ShellConfig.textSecondary
                font.family: "Red Hat Mono"
                font.pixelSize: 9
            }
        }

        Rectangle {
            Layout.fillWidth: true
            Layout.preferredHeight: 36
            radius: 11
            color: Services.ShellConfig.bgCard
            border.width: 1
            border.color: Services.ShellConfig.borderSubtle

            RowLayout {
                anchors.fill: parent
                anchors.leftMargin: 10
                anchors.rightMargin: 10
                spacing: 8

                Text {
                    text: String.fromCodePoint(root.commandMode ? 0xf120 : 0xf002)
                    color: Services.ShellConfig.accentColor
                    font.family: "Symbols Nerd Font"
                    font.pixelSize: 13
                }

                Item {
                    Layout.fillWidth: true
                    Layout.fillHeight: true
                    TextInput {
                        id: searchInput
                        anchors.fill: parent
                        verticalAlignment: TextInput.AlignVCenter
                        text: root.queryText
                        color: Services.ShellConfig.textPrimary
                        selectionColor: Services.ShellConfig.accentColor
                        selectedTextColor: Services.ShellConfig.textOnPrimary
                        font.family: "Red Hat Text"
                        font.pixelSize: 11
                        clip: true
                        selectByMouse: true
                        onTextEdited: root.queryText = text

                        Keys.onPressed: event => {
                            if (event.key === Qt.Key_Escape) {
                                root.closeRequested();
                                event.accepted = true;
                            } else if (root.commandMode && root.commandPage > 0
                                    && root.commandQuery.length === 0
                                    && (event.key === Qt.Key_Backspace
                                        || (event.key === Qt.Key_Left
                                            && searchInput.cursorPosition === 0))) {
                                root.commandPage = 0;
                                root.selectedIndex = 0;
                                event.accepted = true;
                            } else if (event.key === Qt.Key_Down) {
                                root.mouseSelectionEnabled = false;
                                root.wheelAccumulator = 0;
                                root.moveSelection(1, 1);
                                event.accepted = true;
                            } else if (event.key === Qt.Key_Up) {
                                root.mouseSelectionEnabled = false;
                                root.wheelAccumulator = 0;
                                root.moveSelection(-1, 1);
                                event.accepted = true;
                            } else if (event.key === Qt.Key_Return
                                    || event.key === Qt.Key_Enter) {
                                root.activateSelection();
                                event.accepted = true;
                            }
                        }
                    }

                    Text {
                        anchors.fill: parent
                        verticalAlignment: Text.AlignVCenter
                        visible: root.queryText.length === 0
                        text: "Buscar aplicaciones"
                        color: Services.ShellConfig.textSecondary
                        font.family: "Red Hat Text"
                        font.pixelSize: 11
                        enabled: false
                    }
                }
            }
        }

        ListView {
            id: appList
            Layout.fillWidth: true
            Layout.fillHeight: true
            clip: true
            spacing: 2
            model: root.filteredItems
            currentIndex: root.selectedIndex
            boundsBehavior: Flickable.StopAtBounds

            WheelHandler {
                target: appList
                onWheel: event => {
                    const delta = event.angleDelta.y !== 0
                        ? event.angleDelta.y : event.pixelDelta.y;
                    if (delta === 0)
                        return;
                    root.mouseSelectionEnabled = false;
                    const threshold = event.angleDelta.y !== 0 ? 120 : 24;
                    root.wheelAccumulator += delta;
                    const steps = Math.floor(Math.abs(root.wheelAccumulator) / threshold);
                    if (steps > 0) {
                        const direction = root.wheelAccumulator > 0 ? -1 : 1;
                        root.moveSelection(direction, steps);
                        root.wheelAccumulator -= Math.sign(root.wheelAccumulator)
                            * steps * threshold;
                    }
                    event.accepted = true;
                }
            }

            delegate: Rectangle {
                id: appRow
                required property var modelData
                required property int index
                width: appList.width
                height: root.commandMode ? 40 : 34
                radius: 9
                color: root.selectedIndex === appRow.index
                    ? Services.ShellConfig.bgHover : "transparent"

                RowLayout {
                    anchors.fill: parent
                    anchors.leftMargin: 8
                    anchors.rightMargin: 8
                    spacing: 8

                    Image {
                        id: appIcon
                        Layout.preferredWidth: root.commandMode ? 0 : 20
                        Layout.preferredHeight: 20
                        source: !root.commandMode && appRow.modelData.icon
                            ? Quickshell.iconPath(appRow.modelData.icon) : ""
                        sourceSize: Qt.size(20, 20)
                        fillMode: Image.PreserveAspectFit
                        asynchronous: true
                        visible: !root.commandMode && status === Image.Ready
                    }

                    Text {
                        Layout.preferredWidth: root.commandMode ? 20 : 0
                        visible: root.commandMode
                        text: root.commandMode
                            ? String.fromCodePoint(appRow.modelData.icon || 0xf120) : ""
                        color: Services.ShellConfig.accentColor
                        font.family: "Symbols Nerd Font"
                        font.pixelSize: 16
                        horizontalAlignment: Text.AlignHCenter
                        verticalAlignment: Text.AlignVCenter
                    }

                    ColumnLayout {
                        Layout.fillWidth: true

                        Text {
                            Layout.fillWidth: true
                            text: root.commandMode
                                ? appRow.modelData.label
                                : (appRow.modelData.name || "Aplicación")
                            color: Services.ShellConfig.textPrimary
                            font.family: "Red Hat Text"
                            font.pixelSize: 10
                            font.weight: Font.Medium
                            elide: Text.ElideRight
                        }

                        Text {
                            Layout.fillWidth: true
                            visible: root.commandMode
                            text: root.commandMode ? appRow.modelData.description : ""
                            color: Services.ShellConfig.textSecondary
                            font.family: "Red Hat Text"
                            font.pixelSize: 8
                            elide: Text.ElideRight
                        }
                    }
                }

                MouseArea {
                    anchors.fill: parent
                    hoverEnabled: true
                    cursorShape: Qt.PointingHandCursor
                    onEntered: {
                        if (root.mouseSelectionEnabled)
                            root.selectedIndex = appRow.index;
                    }
                    onPositionChanged: {
                        root.mouseSelectionEnabled = true;
                        root.selectedIndex = appRow.index;
                    }
                    onClicked: {
                        root.selectedIndex = appRow.index;
                        root.activateSelection();
                    }
                }
            }

            Text {
                anchors.centerIn: parent
                text: root.commandMode
                    ? "No se encontraron comandos" : "No se encontraron aplicaciones"
                color: Services.ShellConfig.textSecondary
                font.family: "Red Hat Text"
                font.pixelSize: 11
                visible: root.filteredItems.length === 0
            }
        }
    }

    Connections {
        target: root
        function onFilteredItemsChanged() {
            if (root.selectedIndex >= root.filteredItems.length)
                root.selectedIndex = Math.max(0,
                    root.filteredItems.length - 1);
        }
    }
}
