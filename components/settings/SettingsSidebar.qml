import QtQuick
import QtQuick.Layouts
import "../../services" as Services

Rectangle {
    id: root
    property var categories: []
    property string selectedCategory: ""
    property string queryText: ""

    signal categorySelected(string category)
    signal queryEdited(string query)
    signal resetRequested()

    function focusSearch() { searchInput.forceActiveFocus(); }
    function blurSearch() { searchInput.focus = false; }
    function clearSearch() { root.queryEdited(""); }

    onQueryTextChanged: {
        if (searchInput.text !== root.queryText)
            searchInput.text = root.queryText;
    }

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
                text: root.queryText
                onTextEdited: root.queryEdited(text)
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
                            root.categorySelected(modelData);
                            root.queryEdited("");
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
                onClicked: root.resetRequested()
            }
        }
    }
}
