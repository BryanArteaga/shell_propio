import QtQuick
import QtQuick.Effects
import QtQuick.Layouts
import Quickshell
import Quickshell.Io
import Quickshell.Wayland
import "../../services" as Services

PanelWindow {
    id: root

    required property var clipboardService
    property bool active: false
    property bool windowVisible: false
    property string queryText: ""
    property int selectedIndex: 0

    signal closeRequested()
    signal toggleRequested()

    readonly property var filteredEntries: {
        const query = root.queryText.trim().toLowerCase();
        const entries = root.clipboardService ? root.clipboardService.entries : [];
        return entries.filter(entry => query.length === 0
            || String(entry.preview || "").toLowerCase().includes(query))
            .slice(0, root.clipboardService
                ? Math.max(1, Number(root.clipboardService.maxEntries)) : 50);
    }

    function activateSelection() {
        const entry = root.filteredEntries[root.selectedIndex];
        if (!entry || !root.clipboardService)
            return;
        root.clipboardService.copyEntry(entry.id);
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

    WlrLayershell.namespace: "shell-propio-clipboard"
    WlrLayershell.layer: WlrLayer.Overlay
    WlrLayershell.keyboardFocus: root.active
        ? WlrKeyboardFocus.Exclusive : WlrKeyboardFocus.None

    IpcHandler {
        target: "clipboard"
        function toggle(): void {
            root.toggleRequested();
        }
    }

    onActiveChanged: {
        if (root.active) {
            closeTimer.stop();
            root.windowVisible = true;
            root.queryText = "";
            root.selectedIndex = 0;
            if (root.clipboardService)
                root.clipboardService.refresh();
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
    }

    Connections {
        target: root.clipboardService
        function onEntriesChanged() {
            root.selectedIndex = 0;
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
            Number(Services.ShellConfig.getSetting("modalBackdropOpacity")))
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
        width: 520
        height: 420
        radius: Services.ShellConfig.getSetting("radiusMode") === "compact" ? 16 : 22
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
                } else if (event.key === Qt.Key_Down) {
                    const count = root.filteredEntries.length;
                    if (count > 0)
                        root.selectedIndex = (root.selectedIndex + 1) % count;
                    event.accepted = true;
                } else if (event.key === Qt.Key_Up) {
                    const count = root.filteredEntries.length;
                    if (count > 0)
                        root.selectedIndex = (root.selectedIndex - 1 + count) % count;
                    event.accepted = true;
                } else if ((event.modifiers & Qt.ControlModifier)
                        && event.key === Qt.Key_Delete) {
                    const entry = root.filteredEntries[root.selectedIndex];
                    if (entry && root.clipboardService)
                        root.clipboardService.deleteEntry(entry.id);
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
                        anchors.rightMargin: 8
                        spacing: 10

                        Text {
                            text: String.fromCodePoint(0xf035c)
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
                                font.pixelSize: 12
                                text: root.queryText
                                selectByMouse: true
                                clip: true
                                onTextEdited: root.queryText = text
                            }

                            Text {
                                anchors.fill: parent
                                verticalAlignment: Text.AlignVCenter
                                text: "Filtrar historial…"
                                color: Services.ShellConfig.textSecondary
                                font.family: "Red Hat Text"
                                font.pixelSize: 12
                                visible: searchInput.text.length === 0
                                enabled: false
                            }
                        }

                        Rectangle {
                            Layout.preferredWidth: 72
                            Layout.preferredHeight: 30
                            radius: 15
                            color: wipeMouse.containsMouse
                                ? Services.ShellConfig.accentWithAlpha(0.1098)
                                : Services.ShellConfig.bgHover
                            border.width: 1
                            border.color: Services.ShellConfig.borderSubtle

                            Text {
                                anchors.centerIn: parent
                                text: "Limpiar"
                                color: Services.ShellConfig.textPrimary
                                font.family: "Red Hat Text"
                                font.pixelSize: 10
                            }

                            MouseArea {
                                id: wipeMouse
                                anchors.fill: parent
                                hoverEnabled: true
                                cursorShape: Qt.PointingHandCursor
                                onClicked: {
                                    if (root.clipboardService)
                                        root.clipboardService.wipe();
                                }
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
                        id: clipboardList
                        anchors.fill: parent
                        anchors.margins: 8
                        clip: true
                        spacing: 3
                        model: root.filteredEntries
                        currentIndex: root.selectedIndex
                        boundsBehavior: Flickable.StopAtBounds

                        delegate: Rectangle {
                            id: clipboardRow
                            required property var modelData
                            required property int index
                            width: clipboardList.width
                            height: 44
                            radius: 12
                            color: root.selectedIndex === clipboardRow.index
                                ? Services.ShellConfig.bgHover : "transparent"

                            Rectangle {
                                width: 3
                                height: 26
                                radius: 2
                                color: Services.ShellConfig.accentColor
                                anchors.left: parent.left
                                anchors.verticalCenter: parent.verticalCenter
                                visible: root.selectedIndex === clipboardRow.index
                            }

                            RowLayout {
                                anchors.fill: parent
                                anchors.leftMargin: 13
                                anchors.rightMargin: 12
                                spacing: 10

                                Text {
                                    visible: clipboardRow.modelData.isImage
                                        && root.clipboardService
                                        && root.clipboardService.imageLabels
                                    text: "[Imagen]"
                                    color: Services.ShellConfig.accentColor
                                    font.family: "Red Hat Text"
                                    font.pixelSize: 10
                                    font.weight: Font.DemiBold
                                }

                                Text {
                                    Layout.fillWidth: true
                                    text: clipboardRow.modelData.preview || "(sin vista previa)"
                                    color: Services.ShellConfig.textPrimary
                                    font.family: "Red Hat Text"
                                    font.pixelSize: 11
                                    elide: Text.ElideRight
                                    maximumLineCount: 1
                                }
                            }

                            MouseArea {
                                anchors.fill: parent
                                hoverEnabled: true
                                cursorShape: Qt.PointingHandCursor
                                onEntered: root.selectedIndex = clipboardRow.index
                                onClicked: {
                                    root.selectedIndex = clipboardRow.index;
                                    root.activateSelection();
                                }
                            }
                        }
                    }

                    Text {
                        anchors.centerIn: parent
                        text: root.clipboardService && root.clipboardService.loading
                            ? "Cargando historial…"
                            : (root.clipboardService && root.clipboardService.errorMessage
                                ? root.clipboardService.errorMessage : "Historial vacío")
                        color: Services.ShellConfig.textSecondary
                        font.family: "Red Hat Text"
                        font.pixelSize: 12
                        visible: root.filteredEntries.length === 0
                    }
                }
            }
        }
    }
}
