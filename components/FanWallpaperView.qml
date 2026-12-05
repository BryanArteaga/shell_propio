import QtQuick
import QtQuick.Effects
import "../services" as Services

Item {
    id: root

    required property var wallpaperService
    property int currentIndex: 0

    readonly property int repeatCount: {
        const count = root.wallpaperService ? root.wallpaperService.paths.length : 0;
        return count >= 6 ? 3 : 11;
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

    Repeater {
        model: root.repeatedPaths

        delegate: Item {
            id: card
            required property int index
            required property string modelData

            readonly property int offset: index - root.currentDisplayIndex
            readonly property bool isCurrent: offset === 0
            readonly property int wallpaperIndex: {
                const count = root.wallpaperService
                    ? root.wallpaperService.paths.length : 0;
                if (count === 0)
                    return -1;
                return ((index % count) + count) % count;
            }

            width: 210
            height: 310
            x: (parent.width / 2 - width / 2) + (offset * 92)
            y: (parent.height / 2 - height / 2)
                + (offset === 0 ? -36 : (16 - Math.min(Math.abs(offset), 5) * 2.5))
            z: 100 - Math.abs(offset)
            rotation: offset * 2.1
            scale: isCurrent ? 1.08 : 0.94
            opacity: isCurrent ? 1.0 : Math.max(0.45, 1.0 - Math.abs(offset) * 0.11)
            visible: offset >= -5 && offset <= 5

            Behavior on x {
                NumberAnimation { duration: 220; easing.type: Easing.OutCubic }
            }
            Behavior on y {
                NumberAnimation { duration: 220; easing.type: Easing.OutCubic }
            }
            Behavior on rotation {
                NumberAnimation { duration: 220; easing.type: Easing.OutCubic }
            }
            Behavior on scale {
                NumberAnimation { duration: 220; easing.type: Easing.OutCubic }
            }
            Behavior on opacity {
                NumberAnimation { duration: 220; easing.type: Easing.OutCubic }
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
                shadowColor: "#ee000000"
                shadowBlur: 0.9
                shadowVerticalOffset: 12
                shadowHorizontalOffset: 0
            }

            Rectangle {
                id: preview
                anchors.fill: parent
                radius: 18
                color: Services.ShellConfig.bgCard
                border.width: card.isCurrent ? 3 : 2
                border.color: card.isCurrent ? Services.ShellConfig.accentColor : Services.ShellConfig.borderSubtle
                clip: true
                antialiasing: true

                Image {
                    id: wallpaperImage
                    anchors.fill: parent
                    anchors.margins: preview.border.width
                    source: card.wallpaperIndex >= 0 && Math.abs(card.offset) <= 6
                        ? root.wallpaperUrl(root.wallpaperService.paths[card.wallpaperIndex])
                        : ""
                    sourceSize: Qt.size(420, 620)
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
                    anchors {
                        left: parent.left
                        right: parent.right
                        bottom: parent.bottom
                    }
                    height: 54
                    radius: preview.radius
                    gradient: Gradient {
                        orientation: Gradient.Vertical
                        GradientStop { position: 0.0; color: "#00000000" }
                        GradientStop { position: 1.0; color: "#dd000000" }
                    }

                    Text {
                        anchors.centerIn: parent
                        width: parent.width - 18
                        text: root.wallpaperName(root.wallpaperService.paths[card.wallpaperIndex])
                        color: Services.ShellConfig.textPrimary
                        font.family: "Red Hat Text"
                        font.pixelSize: card.isCurrent ? 14 : 12
                        font.weight: card.isCurrent ? Font.Bold : Font.Medium
                        horizontalAlignment: Text.AlignHCenter
                        elide: Text.ElideRight
                    }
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
