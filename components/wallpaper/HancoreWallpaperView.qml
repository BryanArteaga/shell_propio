import QtQuick
import QtQuick.Effects
import QtQuick.Layouts
import "../../services" as Services

Item {
    id: root

    required property var wallpaperService
    property int currentIndex: 0
    readonly property int centerCardWidth: 600
    readonly property int sideCardWidth: 74
    readonly property int cardHeight: 338

    readonly property int repeatCount: {
        const count = root.wallpaperService ? root.wallpaperService.paths.length : 0;
        return count > 0 ? 2 * Math.ceil(4 / count) + 1 : 1;
    }
    readonly property var repeatedPaths: {
        const paths = root.wallpaperService ? root.wallpaperService.paths : [];
        let items = [];
        for (let i = 0; i < root.repeatCount; i++)
            items = items.concat(paths);
        return items;
    }
    readonly property int currentDisplayIndex: {
        const count = root.wallpaperService ? root.wallpaperService.paths.length : 0;
        return count * Math.floor(root.repeatCount / 2) + root.currentIndex;
    }

    signal closeRequested()
    signal navigationRequested(int direction)

    function wallpaperName(path) {
        return String(path || "").split("/").pop()
            .replace(/\.[^.]+$/, "")
            .replace(/[-_]+/g, " ");
    }

    function wallpaperUrl(path) {
        return "file://" + String(path || "").split("/")
            .map(segment => encodeURIComponent(segment))
            .join("/");
    }

    function stepSelection(direction) {
        const count = root.wallpaperService ? root.wallpaperService.paths.length : 0;
        if (count > 0)
            root.currentIndex = (root.currentIndex + direction + count) % count;
    }

    function applySelection() {
        const paths = root.wallpaperService ? root.wallpaperService.paths : [];
        const path = paths[root.currentIndex];
        if (!path)
            return;
        root.wallpaperService.apply(path);
        root.closeRequested();
    }

    focus: true

    Keys.priority: Keys.BeforeItem
    Keys.onPressed: event => {
        if (event.key === Qt.Key_Escape) {
            root.closeRequested();
            event.accepted = true;
        } else if (event.key === Qt.Key_Left) {
            root.navigationRequested(-1);
            event.accepted = true;
        } else if (event.key === Qt.Key_Right) {
            root.navigationRequested(1);
            event.accepted = true;
        } else if (event.key === Qt.Key_Return || event.key === Qt.Key_Enter) {
            root.applySelection();
            event.accepted = true;
        }
    }

    Row {
        id: cards
        width: root.centerCardWidth + (8 * root.sideCardWidth) + (8 * spacing)
        height: root.cardHeight
        spacing: 8
        anchors.centerIn: parent
        anchors.horizontalCenterOffset: 24

        Repeater {
            model: root.repeatedPaths

            delegate: Item {
                id: card
                required property int index
                required property string modelData

                readonly property int position: index - root.currentDisplayIndex
                readonly property bool isCurrent: position === 0
                readonly property int wallpaperIndex: {
                    const count = root.wallpaperService
                        ? root.wallpaperService.paths.length : 0;
                    if (count === 0)
                        return -1;
                    return ((index % count) + count) % count;
                }

                width: isCurrent ? root.centerCardWidth : root.sideCardWidth
                height: root.cardHeight
                visible: position >= -4 && position <= 4
                z: isCurrent ? 1 : 0

                Behavior on width {
                    NumberAnimation { duration: 220; easing.type: Easing.OutQuint }
                }
                transform: Matrix4x4 {
                    matrix: Qt.matrix4x4(
                        1, -0.14, 0, 0,
                        0, 1, 0, 0,
                        0, 0, 1, 0,
                        0, 0, 0, 1
                    )
                }

                Rectangle {
                    id: shadowSource
                    anchors.fill: preview
                    radius: preview.radius
                    color: Services.ShellConfig.bgCard
                    visible: false
                    layer.enabled: true
                }

                MultiEffect {
                    anchors.fill: shadowSource
                    source: shadowSource
                    autoPaddingEnabled: true
                    shadowEnabled: card.isCurrent
                    shadowColor: "#dd000000"
                    shadowBlur: 0.95
                    shadowVerticalOffset: 12
                    shadowHorizontalOffset: 0
                }

                Rectangle {
                    id: preview
                    width: card.width
                    height: root.cardHeight
                    anchors.top: parent.top
                    radius: card.isCurrent ? 16 : 12
                    color: Services.ShellConfig.bgCard
                    border.width: card.isCurrent ? 2 : 1
                    border.color: card.isCurrent ? Services.ShellConfig.accentColor : Services.ShellConfig.borderSubtle
                    clip: true
                    antialiasing: true

                    Image {
                        id: wallpaperImage
                        anchors.fill: parent
                        anchors.margins: preview.border.width
                        source: card.wallpaperIndex >= 0 && Math.abs(card.position) <= 4
                            ? root.wallpaperUrl(root.wallpaperService.paths[card.wallpaperIndex])
                            : ""
                        sourceSize: card.isCurrent
                            ? Qt.size(900, 506) : Qt.size(450, 338)
                        fillMode: Image.PreserveAspectCrop
                        asynchronous: true
                        cache: true
                        retainWhileLoading: true
                        smooth: true
                        mipmap: true
                        antialiasing: true
                        visible: false
                        layer.enabled: true
                        layer.smooth: true
                    }

                    Rectangle {
                        id: roundedImageMask
                        anchors.fill: wallpaperImage
                        radius: Math.max(0, preview.radius - preview.border.width)
                        color: Services.ShellConfig.textPrimary
                        visible: false
                        antialiasing: true
                        layer.enabled: true
                        layer.smooth: true
                    }

                    MultiEffect {
                        anchors.fill: wallpaperImage
                        source: wallpaperImage
                        maskEnabled: true
                        maskSource: roundedImageMask
                        maskThresholdMin: 0.5
                        maskSpreadAtMin: 1
                        maskSpreadAtMax: 1
                        visible: card.visible
                    }

                    Rectangle {
                        anchors.fill: parent
                        radius: preview.radius
                        color: "transparent"
                        border.width: preview.border.width
                        border.color: preview.border.color
                        antialiasing: true
                    }

                    MouseArea {
                        anchors.fill: parent
                        cursorShape: Qt.PointingHandCursor
                        onClicked: {
                            if (card.isCurrent)
                                root.applySelection();
                            else
                                root.currentIndex = card.wallpaperIndex;
                        }
                    }
                }

            }
        }
    }

    Rectangle {
        width: 290
        height: 32
        x: (parent.width - width) / 2
        y: cards.y + cards.height + 12
        radius: 12
        color: Services.ShellConfig.bgPrimary
        border.width: 1
        border.color: Services.ShellConfig.borderSubtle

        RowLayout {
            anchors.fill: parent
            anchors.leftMargin: 10
            anchors.rightMargin: 10
            spacing: 8

            Text {
                Layout.fillWidth: true
                text: {
                    const paths = root.wallpaperService ? root.wallpaperService.paths : [];
                    return paths.length > 0
                        ? root.wallpaperName(paths[root.currentIndex]) : "Sin wallpapers";
                }
                color: Services.ShellConfig.textPrimary
                font.family: "Red Hat Text"
                font.pixelSize: 10
                font.weight: Font.DemiBold
                elide: Text.ElideRight
            }

            Text {
                Layout.preferredWidth: 52
                horizontalAlignment: Text.AlignRight
                text: {
                    const count = root.wallpaperService
                        ? root.wallpaperService.paths.length : 0;
                    return count > 0 ? (root.currentIndex + 1) + " / " + count : "0 / 0";
                }
                color: Services.ShellConfig.textSecondary
                font.family: "Red Hat Text"
                font.pixelSize: 9
            }
        }
    }
}
