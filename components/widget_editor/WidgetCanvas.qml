import QtQuick
import "../"
import "../../services" as Services

Item {
    id: root
    required property var editor
    property Item mediaFrame: null
    property Item calendarFrame: null

    signal interactiveFramesChanged(var mediaFrame, var calendarFrame)

    function updateInteractiveFrames() {
        let media = null;
        let calendar = null;
        for (let i = 0; i < widgetRepeater.count; i++) {
            const item = widgetRepeater.itemAt(i);
            if (!item || !item.visible)
                continue;
            if (item.widgetData.type === "media" && !media)
                media = item;
            else if (item.widgetData.type === "calendar" && !calendar)
                calendar = item;
        }
        root.mediaFrame = media;
        root.calendarFrame = calendar;
        root.interactiveFramesChanged(media, calendar);
    }

    function requestPaint() {
        alignmentCanvas.requestPaint();
    }

    Canvas {
        id: alignmentCanvas
        anchors.fill: parent
        visible: editor.active && (editor.gridVisible
            || editor.verticalGuideActive || editor.horizontalGuideActive)
        renderTarget: Canvas.FramebufferObject
        onPaint: {
            const context = getContext("2d");
            context.clearRect(0, 0, width, height);
            if (editor.gridVisible) {
                context.strokeStyle = "#1a1b2680";
                context.lineWidth = 1;
                context.beginPath();
                for (let x = 0; x <= width; x += editor.gridStep) {
                    context.moveTo(x + 0.5, 0);
                    context.lineTo(x + 0.5, height);
                }
                for (let y = 0; y <= height; y += editor.gridStep) {
                    context.moveTo(0, y + 0.5);
                    context.lineTo(width, y + 0.5);
                }
                context.stroke();
            }
            context.strokeStyle = Services.ShellConfig.accentWithAlpha(0.35);
            context.lineWidth = 1;
            context.beginPath();
            context.moveTo(width / 2, 0);
            context.lineTo(width / 2, height);
            context.moveTo(0, height / 2);
            context.lineTo(width, height / 2);
            context.stroke();
            context.strokeStyle = Services.ShellConfig.accentColor;
            context.lineWidth = 2;
            context.beginPath();
            if (editor.verticalGuideActive) {
                context.moveTo(width / 2, 0);
                context.lineTo(width / 2, height);
            }
            if (editor.horizontalGuideActive) {
                context.moveTo(0, height / 2);
                context.lineTo(width, height / 2);
            }
            context.stroke();
        }
        onWidthChanged: requestPaint()
        onHeightChanged: requestPaint()
    }

    Repeater {
        id: widgetRepeater
        model: editor.displayWidgets
        onCountChanged: Qt.callLater(root.updateInteractiveFrames)

        delegate: Item {
            id: widgetFrame
            required property var modelData
            required property int index
            property var widgetData: modelData
            property real frameX: Number(widgetData.x || 0)
            property real frameY: Number(widgetData.y || 0)
            property real frameWidth: Math.max(editor.minimumWidgetWidth,
                Number(widgetData.width || 280))
            property real frameHeight: Math.max(editor.minimumWidgetHeight,
                Number(widgetData.height || 160))
            property var dragStart: null
            property var resizeStart: null
            x: frameX
            y: frameY
            width: frameWidth
            height: frameHeight
            z: Number(widgetData.z || index + 1)
            visible: widgetData.visible !== false || editor.active
            opacity: widgetData.visible === false ? 0.42 : 1

            function syncFrame() {
                frameX = Number(widgetData.x || 0);
                frameY = Number(widgetData.y || 0);
                frameWidth = Math.max(editor.minimumWidgetWidth,
                    Number(widgetData.width || 280));
                frameHeight = Math.max(editor.minimumWidgetHeight,
                    Number(widgetData.height || 160));
            }

            onWidgetDataChanged: syncFrame()

            Rectangle {
                id: widgetCard
                anchors.fill: parent
                radius: 18
                color: Qt.rgba(Services.ShellConfig.bgCard.r,
                    Services.ShellConfig.bgCard.g, Services.ShellConfig.bgCard.b,
                    Number(widgetFrame.widgetData.backgroundOpacity === undefined
                        ? 0.92 : widgetFrame.widgetData.backgroundOpacity))
                border.width: editor.active
                    && editor.selectedWidgetId === widgetFrame.widgetData.id ? 2 : 1
                border.color: editor.active
                    && editor.selectedWidgetId === widgetFrame.widgetData.id
                    ? Services.ShellConfig.accentColor
                    : Services.ShellConfig.borderSubtle

                DesktopWidgetContent {
                    anchors.fill: parent
                    anchors.margins: 10
                    widgetType: widgetFrame.widgetData.type
                    widgetData: widgetFrame.widgetData
                    mediaService: editor.mediaService
                    systemMetrics: editor.systemMetrics
                    weatherService: editor.weatherService
                }

                TapHandler {
                    enabled: editor.active
                    onTapped: {
                        editor.selectedWidgetId = widgetFrame.widgetData.id;
                        editor.forceActiveFocus();
                    }
                }
            }

            DragHandler {
                id: widgetDrag
                enabled: editor.active
                target: null
                onActiveChanged: {
                    if (active) {
                        editor.selectedWidgetId = widgetFrame.widgetData.id;
                        editor.forceActiveFocus();
                        widgetFrame.dragStart = {
                            x: widgetFrame.frameX,
                            y: widgetFrame.frameY
                        };
                    } else {
                        editor.commitFrame(widgetFrame);
                        widgetFrame.dragStart = null;
                    }
                }
                onTranslationChanged: {
                    if (!active || !widgetFrame.dragStart)
                        return;
                    widgetFrame.frameX = widgetFrame.dragStart.x + translation.x;
                    widgetFrame.frameY = widgetFrame.dragStart.y + translation.y;
                    editor.updateGuides(widgetFrame);
                }
            }

            Repeater {
                model: 8
                delegate: Rectangle {
                    required property int index
                    visible: editor.active
                        && editor.selectedWidgetId === widgetFrame.widgetData.id
                    width: 10
                    height: 10
                    radius: 2
                    x: editor.handleX(index, widgetFrame.width)
                    y: editor.handleY(index, widgetFrame.height)
                    z: 2
                    color: index % 2 === 0
                        ? Services.ShellConfig.accentColor : Services.ShellConfig.textPrimary
                    border.width: 1
                    border.color: Services.ShellConfig.bgPrimary

                    DragHandler {
                        id: resizeDrag
                        enabled: editor.active
                        target: null
                        onActiveChanged: {
                            if (active) {
                                editor.selectedWidgetId = widgetFrame.widgetData.id;
                                widgetFrame.resizeStart = {
                                    x: widgetFrame.frameX,
                                    y: widgetFrame.frameY,
                                    width: widgetFrame.frameWidth,
                                    height: widgetFrame.frameHeight
                                };
                            } else {
                                editor.commitFrame(widgetFrame);
                                widgetFrame.resizeStart = null;
                            }
                        }
                        onTranslationChanged: {
                            if (!active)
                                return;
                            editor.resizeFrame(widgetFrame, index,
                                translation.x, translation.y);
                        }
                    }
                }
            }
        }
    }
}
