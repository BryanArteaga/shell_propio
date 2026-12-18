import QtQuick
import QtQuick.Effects
import "../../services" as Services

Item {
    id: root

    required property var wallpaperService
    property int currentIndex: 0
    readonly property int cardWidth: 210
    readonly property int cardHeight: 310

    signal closeRequested()
    signal navigationRequested(int direction)

    function wrappedIndex(index) {
        const count = root.wallpaperService ? root.wallpaperService.paths.length : 0;
        return count > 0 ? ((index % count) + count) % count : 0;
    }

    function initializeSelection(index) {
        root.currentIndex = root.wrappedIndex(index);
    }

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
            root.currentIndex = root.wrappedIndex(root.currentIndex + direction);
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

    Connections {
        target: root.wallpaperService
        function onPathsChanged() {
            root.initializeSelection(root.currentIndex);
        }
    }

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
        model: root.wallpaperService ? root.wallpaperService.paths : []

        delegate: Item {
            id: card
            required property string modelData
            required property int index

            readonly property real offset: index - root.currentIndex
            readonly property bool isCurrent: index === root.currentIndex

            width: root.cardWidth
            height: root.cardHeight
            x: root.width / 2 - root.cardWidth / 2
                + (offset * (root.cardWidth * 0.36))
            y: root.height / 2 - root.cardHeight / 2
                + (card.isCurrent ? -10 : (Math.abs(offset) * 3))
            rotation: Math.max(-9, Math.min(9, offset * 1.6))
            transformOrigin: Item.Bottom
            scale: card.isCurrent
                ? 1.04 : Math.max(0.86, 0.96 - Math.abs(offset) * 0.025)
            z: 100 - Math.round(Math.abs(offset))
            visible: Math.abs(offset) <= 5
            opacity: Math.max(0, 1.0 - Math.max(0, Math.abs(offset) - 3) * 0.45)

            Behavior on x {
                NumberAnimation { duration: 240; easing.type: Easing.OutCubic }
            }
            Behavior on y {
                NumberAnimation { duration: 240; easing.type: Easing.OutCubic }
            }
            Behavior on rotation {
                NumberAnimation { duration: 240; easing.type: Easing.OutCubic }
            }
            Behavior on scale {
                NumberAnimation { duration: 240; easing.type: Easing.OutCubic }
            }
            Behavior on opacity {
                NumberAnimation { duration: 240; easing.type: Easing.OutCubic }
            }

            Rectangle {
                id: shadowSource
                anchors.fill: preview
                radius: preview.radius
                color: Services.ShellConfig.bgCard
                visible: false
                layer.enabled: card.isCurrent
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
                visible: card.visible && card.isCurrent
            }

            Rectangle {
                id: preview
                anchors.fill: parent
                radius: 18
                color: Services.ShellConfig.bgCard
                border.width: card.isCurrent ? 2 : 1
                border.color: card.isCurrent
                    ? Services.ShellConfig.accentColor
                    : Services.ShellConfig.borderSubtle
                clip: true
                antialiasing: true

                Image {
                    id: wallpaperImage
                    anchors.fill: parent
                    anchors.margins: preview.border.width
                    source: card.visible ? root.wallpaperUrl(card.modelData) : ""
                    sourceSize: card.isCurrent
                        ? Qt.size(420, 620) : Qt.size(260, 384)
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
                    visible: card.isCurrent
                    gradient: Gradient {
                        orientation: Gradient.Vertical
                        GradientStop { position: 0.0; color: "#00000000" }
                        GradientStop { position: 1.0; color: "#dd000000" }
                    }

                    Text {
                        anchors.centerIn: parent
                        width: parent.width - 18
                        text: root.wallpaperName(card.modelData)
                        color: "#f4f5fa"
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
                            root.currentIndex = card.index;
                    }
                }
            }
        }
    }
}
