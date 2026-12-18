import QtQuick
import QtQuick.Effects
import QtQuick.Layouts
import "../services" as Services

Item {
    id: root

    property bool active: false
    property var widgets: []
    property var mediaService: null
    property var systemMetrics: null
    property var weatherService: null
    property int gridStep: 16
    property bool snapToGrid: true
    property bool gridVisible: true
    property string selectedWidgetId: ""
    property string selectedWidgetType: "dot-clock"
    property int minimumWidgetWidth: 120
    property int minimumWidgetHeight: 88
    property bool addMenuOpen: false
    property bool settingsPopoverOpen: false
    property bool verticalGuideActive: false
    property bool horizontalGuideActive: false
    property var workingWidgets: []
    property Item mediaFrame: null
    property Item calendarFrame: null

    function updateInteractiveFrames() {
        let m = null;
        let c = null;
        for (let i = 0; i < widgetRepeater.count; i++) {
            const it = widgetRepeater.itemAt(i);
            if (!it || !it.visible)
                continue;
            if (it.widgetData.type === "media" && !m)
                m = it;
            else if (it.widgetData.type === "calendar" && !c)
                c = it;
        }
        mediaFrame = m;
        calendarFrame = c;
    }

    signal widgetListChanged(var widgetList)
    signal editFinished()

    readonly property var widgetTypes: [
        { id: "dot-clock", label: "Reloj Dot-Matrix" },
        { id: "greeting", label: "Saludo y Resumen" },
        { id: "weather", label: "Clima Circular" },
        { id: "calendar", label: "Calendario" },
        { id: "dial", label: "Dial Circular" },
        { id: "media", label: "Reproductor Multimedia" },
        { id: "system", label: "Sistema y Gráfica" },
        { id: "depth-clock", label: "Depth Clock" }
    ]
    readonly property var displayWidgets: root.active
        ? root.workingWidgets : (Array.isArray(root.widgets) ? root.widgets : [])
    readonly property var selectedWidget: {
        return root.displayWidgets.find(widget =>
            widget.id === root.selectedWidgetId) || null;
    }

    function cloneWidgets(widgets) {
        return Array.isArray(widgets)
            ? widgets.map(widget => Object.assign({}, widget)) : [];
    }

    function widgetLabel(type) {
        const found = root.widgetTypes.find(widget => widget.id === type);
        return found ? found.label : "Widget";
    }

    function addWidget(type) {
        const defaults = {
            "dot-clock": { width: 300, height: 150 },
            greeting: { width: 330, height: 150 },
            weather: { width: 220, height: 220 },
            calendar: { width: 300, height: 250 },
            dial: { width: 200, height: 200 },
            media: { width: 360, height: 150 },
            system: { width: 330, height: 220 },
            "depth-clock": { width: 460, height: 180 }
        };
        const size = defaults[type] || { width: 280, height: 160 };
        const nextId = "desktop-widget-" + Date.now() + "-"
            + Math.floor(Math.random() * 100000);
        const widget = {
            id: nextId,
            type: type,
            x: Math.round((root.width - size.width) / 2),
            y: Math.round((root.height - size.height) / 2),
            width: size.width,
            height: size.height,
            backgroundOpacity: 0.92,
            visible: true,
            z: root.nextZIndex()
        };
        const updated = root.cloneWidgets(root.workingWidgets);
        updated.push(widget);
        root.workingWidgets = updated;
        root.selectedWidgetId = nextId;
        root.emitWidgets();
    }

    function nextZIndex() {
        let highest = 0;
        for (const widget of root.displayWidgets)
            highest = Math.max(highest, Number(widget.z) || 0);
        return highest + 1;
    }

    function emitWidgets() {
        root.widgetListChanged(root.cloneWidgets(root.workingWidgets));
    }

    function updateWidget(widgetId, changes) {
        const updated = root.cloneWidgets(root.workingWidgets);
        const index = updated.findIndex(widget => widget.id === widgetId);
        if (index < 0)
            return;
        updated[index] = Object.assign({}, updated[index], changes);
        root.workingWidgets = updated;
        root.emitWidgets();
    }

    function moveSelected(dx, dy) {
        if (!root.selectedWidget)
            return;
        const step = root.snapToGrid ? root.gridStep : 1;
        root.updateWidget(root.selectedWidgetId, {
            x: Math.max(0, Math.min(root.width - root.selectedWidget.width,
                root.selectedWidget.x + dx * step)),
            y: Math.max(0, Math.min(root.height - root.selectedWidget.height,
                root.selectedWidget.y + dy * step))
        });
    }

    function commitFrame(frame) {
        let x = frame.x;
        let y = frame.y;
        const centerX = x + frame.width / 2;
        const centerY = y + frame.height / 2;
        if (Math.abs(centerX - root.width / 2) < 16)
            x = (root.width - frame.width) / 2;
        if (Math.abs(centerY - root.height / 2) < 16)
            y = (root.height - frame.height) / 2;
        if (root.snapToGrid) {
            x = Math.round(x / root.gridStep) * root.gridStep;
            y = Math.round(y / root.gridStep) * root.gridStep;
        }
        x = Math.max(0, Math.min(root.width - frame.width, x));
        y = Math.max(0, Math.min(root.height - frame.height, y));
        frame.frameX = x;
        frame.frameY = y;
        root.verticalGuideActive = false;
        root.horizontalGuideActive = false;
        root.updateWidget(frame.widgetData.id, {
            x: x,
            y: y,
            width: frame.width,
            height: frame.height
        });
    }

    function updateGuides(frame) {
        root.verticalGuideActive = Math.abs(
            frame.x + frame.width / 2 - root.width / 2) < 16;
        root.horizontalGuideActive = Math.abs(
            frame.y + frame.height / 2 - root.height / 2) < 16;
        alignmentCanvas.requestPaint();
    }

    function duplicateSelected() {
        if (!root.selectedWidget)
            return;
        const clone = Object.assign({}, root.selectedWidget, {
            id: "desktop-widget-" + Date.now() + "-"
                + Math.floor(Math.random() * 100000),
            x: Math.min(root.width - root.selectedWidget.width,
                root.selectedWidget.x + root.gridStep * 2),
            y: Math.min(root.height - root.selectedWidget.height,
                root.selectedWidget.y + root.gridStep * 2),
            z: root.nextZIndex()
        });
        const updated = root.cloneWidgets(root.workingWidgets);
        updated.push(clone);
        root.workingWidgets = updated;
        root.selectedWidgetId = clone.id;
        root.emitWidgets();
    }

    function centerSelected(horizontal) {
        if (!root.selectedWidget)
            return;
        const changes = horizontal
            ? { x: (root.width - root.selectedWidget.width) / 2 }
            : { y: (root.height - root.selectedWidget.height) / 2 };
        root.updateWidget(root.selectedWidgetId, changes);
    }

    function changeZ(direction) {
        if (!root.selectedWidget)
            return;
        const ordered = root.cloneWidgets(root.workingWidgets)
            .sort((a, b) => (Number(a.z) || 0) - (Number(b.z) || 0));
        const selectedIndex = ordered.findIndex(widget =>
            widget.id === root.selectedWidgetId);
        if (selectedIndex < 0)
            return;
        ordered.splice(selectedIndex, 1);
        if (direction > 0)
            ordered.push(root.selectedWidget);
        else
            ordered.unshift(root.selectedWidget);
        ordered.forEach((widget, index) => widget.z = index + 1);
        root.workingWidgets = ordered;
        root.emitWidgets();
    }

    function removeSelected() {
        if (!root.selectedWidget)
            return;
        root.workingWidgets = root.workingWidgets.filter(widget =>
            widget.id !== root.selectedWidgetId);
        root.selectedWidgetId = "";
        root.emitWidgets();
    }

    function toggleSelectedVisibility() {
        if (!root.selectedWidget)
            return;
        root.updateWidget(root.selectedWidgetId, {
            visible: root.selectedWidget.visible === false
        });
    }

    function adjustSize(axis, delta) {
        if (!root.selectedWidget)
            return;
        const changes = {};
        const dimension = axis === "width" ? "width" : "height";
        const limit = axis === "width" ? root.width : root.height;
        const minimum = axis === "width"
            ? root.minimumWidgetWidth : root.minimumWidgetHeight;
        const size = Math.max(Math.min(minimum, limit),
            Math.min(limit, Number(root.selectedWidget[dimension]) + delta));
        changes[dimension] = size;
        changes.x = Math.min(root.width - size,
            Number(root.selectedWidget.x) + (dimension === "width"
                && delta < 0 ? -delta : 0));
        changes.y = Math.min(root.height - size,
            Number(root.selectedWidget.y) + (dimension === "height"
                && delta < 0 ? -delta : 0));
        root.updateWidget(root.selectedWidgetId, changes);
    }

    function adjustOpacity(delta) {
        if (!root.selectedWidget)
            return;
        const opacity = Math.max(0.1, Math.min(1,
            Number(root.selectedWidget.backgroundOpacity === undefined
                ? 0.92 : root.selectedWidget.backgroundOpacity) + delta));
        root.updateWidget(root.selectedWidgetId, { backgroundOpacity: opacity });
    }

    function toggleClockFormat() {
        if (!root.selectedWidget)
            return;
        root.updateWidget(root.selectedWidgetId, {
            use24Hour: root.selectedWidget.use24Hour === false
        });
    }

    function handleX(index, width) {
        switch (index) {
        case 0: case 6: case 7: return -5;
        case 1: case 5: return width / 2 - 5;
        default: return width - 5;
        }
    }

    function handleY(index, height) {
        switch (index) {
        case 0: case 1: case 2: return -5;
        case 3: case 7: return height / 2 - 5;
        default: return height - 5;
        }
    }

    function resizeFrame(frame, index, dx, dy) {
        const start = frame.resizeStart;
        if (!start)
            return;
        const minimumWidth = Math.min(root.minimumWidgetWidth, root.width);
        const minimumHeight = Math.min(root.minimumWidgetHeight, root.height);
        let left = start.x;
        let right = start.x + start.width;
        let top = start.y;
        let bottom = start.y + start.height;
        const movesLeft = index === 0 || index === 6 || index === 7;
        const movesRight = index === 2 || index === 3 || index === 4;
        const movesTop = index === 0 || index === 1 || index === 2;
        const movesBottom = index === 4 || index === 5 || index === 6;

        if (movesLeft)
            left = Math.max(0, Math.min(right - minimumWidth, start.x + dx));
        if (movesRight)
            right = Math.min(root.width, Math.max(left + minimumWidth,
                start.x + start.width + dx));
        if (movesTop)
            top = Math.max(0, Math.min(bottom - minimumHeight, start.y + dy));
        if (movesBottom)
            bottom = Math.min(root.height, Math.max(top + minimumHeight,
                start.y + start.height + dy));

        frame.frameX = left;
        frame.frameY = top;
        frame.frameWidth = Math.max(minimumWidth, right - left);
        frame.frameHeight = Math.max(minimumHeight, bottom - top);
        root.updateGuides(frame);
    }

    onActiveChanged: {
        if (root.active) {
            root.workingWidgets = root.cloneWidgets(root.widgets);
            if (!root.workingWidgets.some(widget =>
                    widget.id === root.selectedWidgetId)
                    && root.workingWidgets.length > 0)
                root.selectedWidgetId = root.workingWidgets[0].id;
            Qt.callLater(() => root.forceActiveFocus());
        } else {
            root.addMenuOpen = false;
            root.settingsPopoverOpen = false;
            root.verticalGuideActive = false;
            root.horizontalGuideActive = false;
        }
    }

    onGridVisibleChanged: alignmentCanvas.requestPaint()
    onGridStepChanged: alignmentCanvas.requestPaint()
    onVerticalGuideActiveChanged: alignmentCanvas.requestPaint()
    onHorizontalGuideActiveChanged: alignmentCanvas.requestPaint()

    Connections {
        target: Services.ShellConfig
        function onAccentColorChanged() {
            alignmentCanvas.requestPaint();
        }
    }

    visible: root.active || root.displayWidgets.length > 0
    focus: root.active
    Keys.onPressed: event => {
        if (!root.active)
            return;
        if (event.key === Qt.Key_Escape) {
            root.editFinished();
            event.accepted = true;
            return;
        }
        if (!root.selectedWidget)
            return;
        switch (event.key) {
        case Qt.Key_Left: root.moveSelected(-1, 0); break;
        case Qt.Key_Right: root.moveSelected(1, 0); break;
        case Qt.Key_Up: root.moveSelected(0, -1); break;
        case Qt.Key_Down: root.moveSelected(0, 1); break;
        default: return;
        }
        event.accepted = true;
    }

    Canvas {
        id: alignmentCanvas
        anchors.fill: parent
        visible: root.active && (root.gridVisible
            || root.verticalGuideActive || root.horizontalGuideActive)
        renderTarget: Canvas.FramebufferObject
        onPaint: {
            const context = getContext("2d");
            context.clearRect(0, 0, width, height);
            if (root.gridVisible) {
                context.strokeStyle = "#1a1b2680";
                context.lineWidth = 1;
                context.beginPath();
                for (let x = 0; x <= width; x += root.gridStep) {
                    context.moveTo(x + 0.5, 0);
                    context.lineTo(x + 0.5, height);
                }
                for (let y = 0; y <= height; y += root.gridStep) {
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
            if (root.verticalGuideActive) {
                context.moveTo(width / 2, 0);
                context.lineTo(width / 2, height);
            }
            if (root.horizontalGuideActive) {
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
        model: root.displayWidgets
        onCountChanged: Qt.callLater(root.updateInteractiveFrames)

        delegate: Item {
            id: widgetFrame
            required property var modelData
            required property int index
            property var widgetData: modelData
            property real frameX: Number(widgetData.x || 0)
            property real frameY: Number(widgetData.y || 0)
            property real frameWidth: Math.max(root.minimumWidgetWidth,
                Number(widgetData.width || 280))
            property real frameHeight: Math.max(root.minimumWidgetHeight,
                Number(widgetData.height || 160))
            property var dragStart: null
            property var resizeStart: null
            x: frameX
            y: frameY
            width: frameWidth
            height: frameHeight
            z: Number(widgetData.z || index + 1)
            visible: widgetData.visible !== false || root.active
            opacity: widgetData.visible === false ? 0.42 : 1

            function syncFrame() {
                frameX = Number(widgetData.x || 0);
                frameY = Number(widgetData.y || 0);
                frameWidth = Math.max(root.minimumWidgetWidth,
                    Number(widgetData.width || 280));
                frameHeight = Math.max(root.minimumWidgetHeight,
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
                border.width: root.active
                    && root.selectedWidgetId === widgetFrame.widgetData.id ? 2 : 1
                border.color: root.active
                    && root.selectedWidgetId === widgetFrame.widgetData.id
                    ? Services.ShellConfig.accentColor
                    : Services.ShellConfig.borderSubtle

                DesktopWidgetContent {
                    anchors.fill: parent
                    anchors.margins: 10
                    widgetType: widgetFrame.widgetData.type
                    widgetData: widgetFrame.widgetData
                    mediaService: root.mediaService
                    systemMetrics: root.systemMetrics
                    weatherService: root.weatherService
                }

                TapHandler {
                    enabled: root.active
                    onTapped: {
                        root.selectedWidgetId = widgetFrame.widgetData.id;
                        root.forceActiveFocus();
                    }
                }
            }

            DragHandler {
                id: widgetDrag
                enabled: root.active
                target: null
                onActiveChanged: {
                    if (active) {
                        root.selectedWidgetId = widgetFrame.widgetData.id;
                        root.forceActiveFocus();
                        widgetFrame.dragStart = {
                            x: widgetFrame.frameX,
                            y: widgetFrame.frameY
                        };
                    } else {
                        root.commitFrame(widgetFrame);
                        widgetFrame.dragStart = null;
                    }
                }
                onTranslationChanged: {
                    if (!active || !widgetFrame.dragStart)
                        return;
                    widgetFrame.frameX = widgetFrame.dragStart.x + translation.x;
                    widgetFrame.frameY = widgetFrame.dragStart.y + translation.y;
                    root.updateGuides(widgetFrame);
                }
            }

            Repeater {
                model: 8
                delegate: Rectangle {
                    required property int index
                    visible: root.active
                        && root.selectedWidgetId === widgetFrame.widgetData.id
                    width: 10
                    height: 10
                    radius: 2
                    x: root.handleX(index, widgetFrame.width)
                    y: root.handleY(index, widgetFrame.height)
                    z: 2
                    color: index % 2 === 0
                        ? Services.ShellConfig.accentColor : Services.ShellConfig.textPrimary
                    border.width: 1
                    border.color: Services.ShellConfig.bgPrimary

                    DragHandler {
                        id: resizeDrag
                        enabled: root.active
                        target: null
                        onActiveChanged: {
                            if (active) {
                                root.selectedWidgetId = widgetFrame.widgetData.id;
                                widgetFrame.resizeStart = {
                                    x: widgetFrame.frameX,
                                    y: widgetFrame.frameY,
                                    width: widgetFrame.frameWidth,
                                    height: widgetFrame.frameHeight
                                };
                            } else {
                                root.commitFrame(widgetFrame);
                                widgetFrame.resizeStart = null;
                            }
                        }
                        onTranslationChanged: {
                            if (!active)
                                return;
                            root.resizeFrame(widgetFrame, index,
                                translation.x, translation.y);
                        }
                    }
                }
            }
        }
    }

    Rectangle {
        id: toolbar
        width: Math.min(parent.width - 40, 1160)
        height: 48
        radius: 16
        color: Services.ShellConfig.bgPrimary
        border.width: 1
        border.color: Services.ShellConfig.borderSubtle
        anchors {
            top: parent.top
            horizontalCenter: parent.horizontalCenter
            topMargin: 24
        }
        visible: root.active
        z: 100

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
            shadowColor: "#99000000"
            shadowBlur: 0.65
            shadowVerticalOffset: 6
        }

        Row {
            anchors.fill: parent
            anchors.leftMargin: 10
            anchors.rightMargin: 10
            spacing: 6

            Text {
                width: 155
                height: parent.height
                verticalAlignment: Text.AlignVCenter
                text: "☰ Widgets de Escritorio"
                color: Services.ShellConfig.textPrimary
                font.family: "Red Hat Text"
                font.pixelSize: 12
                font.weight: Font.DemiBold
                elide: Text.ElideRight
            }

            Rectangle {
                id: typePicker
                width: 174
                height: 32
                anchors.verticalCenter: parent.verticalCenter
                radius: 10
                color: Services.ShellConfig.bgCard
                border.width: 1
                border.color: Services.ShellConfig.borderSubtle

                Text {
                    anchors.fill: parent
                    anchors.leftMargin: 10
                    anchors.rightMargin: 22
                    verticalAlignment: Text.AlignVCenter
                    text: root.widgetLabel(root.selectedWidgetType)
                    color: Services.ShellConfig.textPrimary
                    font.family: "Red Hat Text"
                    font.pixelSize: 9
                    elide: Text.ElideRight
                }

                Text {
                    anchors.right: parent.right
                    anchors.rightMargin: 8
                    anchors.verticalCenter: parent.verticalCenter
                    text: "⌄"
                    color: Services.ShellConfig.accentColor
                    font.pixelSize: 14
                }

                MouseArea {
                    anchors.fill: parent
                    onClicked: root.addMenuOpen = !root.addMenuOpen
                }
            }

            Rectangle {
                width: 34
                height: 32
                anchors.verticalCenter: parent.verticalCenter
                radius: 10
                color: Services.ShellConfig.accentColor

                Text {
                    anchors.centerIn: parent
                    text: "+"
                    color: Services.ShellConfig.textOnAccent
                    font.pixelSize: 21
                    font.weight: Font.Bold
                }

                MouseArea {
                    anchors.fill: parent
                    onClicked: root.addWidget(root.selectedWidgetType)
                }
            }

            Repeater {
                model: [
                    { icon: "󰆏", action: "duplicate", tip: "Duplicar" },
                    { icon: "󰁝", action: "front", tip: "Traer al frente" },
                    { icon: "󰁅", action: "back", tip: "Enviar atrás" },
                    { icon: "󰘞", action: "centerX", tip: "Centrar horizontalmente" },
                    { icon: "󰘟", action: "centerY", tip: "Centrar verticalmente" },
                    { icon: "󰒓", action: "settings", tip: "Ajustes rápidos" },
                    { icon: "󰈈", action: "visibility", tip: "Mostrar / Ocultar" },
                    { icon: "󰆴", action: "remove", tip: "Quitar" }
                ]

                delegate: Rectangle {
                    required property var modelData
                    width: 32
                    height: 32
                    anchors.verticalCenter: parent.verticalCenter
                    radius: 9
                    readonly property color dangerColor: Services.ShellConfig.themePolarity === "light"
                        ? "#d20f39" : "#f38ba8"
                    color: modelData.action === "remove"
                        ? Qt.rgba(dangerColor.r, dangerColor.g, dangerColor.b, 0.12)
                        : (actionMouse.containsMouse
                            ? Services.ShellConfig.accentWithAlpha(0.16)
                            : Services.ShellConfig.bgCard)
                    border.width: 1
                    border.color: modelData.action === "remove"
                        ? Qt.rgba(dangerColor.r, dangerColor.g, dangerColor.b, 0.25)
                        : Services.ShellConfig.borderSubtle
                    opacity: root.selectedWidget ? 1 : 0.42

                    Text {
                        anchors.centerIn: parent
                        text: modelData.icon
                        color: modelData.action === "remove"
                            ? parent.dangerColor : Services.ShellConfig.textPrimary
                        font.family: "Symbols Nerd Font"
                        font.pixelSize: 14
                    }

                    MouseArea {
                        id: actionMouse
                        anchors.fill: parent
                        enabled: Boolean(root.selectedWidget)
                        hoverEnabled: true
                        onClicked: {
                            switch (modelData.action) {
                            case "duplicate": root.duplicateSelected(); break;
                            case "front": root.changeZ(1); break;
                            case "back": root.changeZ(-1); break;
                            case "centerX": root.centerSelected(true); break;
                            case "centerY": root.centerSelected(false); break;
                            case "settings":
                                root.settingsPopoverOpen = !root.settingsPopoverOpen;
                                break;
                            case "visibility": root.toggleSelectedVisibility(); break;
                            case "remove": root.removeSelected(); break;
                            }
                        }
                    }
                }
            }

            Rectangle {
                width: 68
                height: 32
                anchors.verticalCenter: parent.verticalCenter
                radius: 9
                color: root.snapToGrid
                    ? Services.ShellConfig.accentWithAlpha(0.19)
                    : Services.ShellConfig.bgCard
                border.width: 1
                border.color: root.snapToGrid
                    ? Services.ShellConfig.accentColor : Services.ShellConfig.borderSubtle

                Text {
                    anchors.centerIn: parent
                    text: "▦ Rejilla"
                    color: root.snapToGrid
                        ? Services.ShellConfig.accentColor : Services.ShellConfig.textPrimary
                    font.family: "Red Hat Text"
                    font.pixelSize: 9
                }

                MouseArea {
                    anchors.fill: parent
                    onClicked: {
                        root.snapToGrid = !root.snapToGrid;
                        root.gridVisible = root.snapToGrid;
                    }
                }
            }

            Rectangle {
                width: 54
                height: 32
                anchors.verticalCenter: parent.verticalCenter
                radius: 9
                color: Services.ShellConfig.bgCard
                border.width: 1
                border.color: Services.ShellConfig.borderSubtle

                Text {
                    anchors.centerIn: parent
                    text: root.gridStep + " px"
                    color: Services.ShellConfig.textPrimary
                    font.family: "Red Hat Mono"
                    font.pixelSize: 9
                }

                MouseArea {
                    anchors.fill: parent
                    onClicked: {
                        const steps = [8, 16, 24, 32];
                        const index = steps.indexOf(root.gridStep);
                        root.gridStep = steps[(index + 1) % steps.length];
                    }
                }
            }

            Rectangle {
                width: 72
                height: 32
                anchors.verticalCenter: parent.verticalCenter
                radius: 10
                color: Services.ShellConfig.accentColor

                Text {
                    anchors.centerIn: parent
                    text: "Hecho"
                    color: Services.ShellConfig.textOnAccent
                    font.family: "Red Hat Text"
                    font.pixelSize: 10
                    font.weight: Font.Bold
                }

                MouseArea {
                    anchors.fill: parent
                    onClicked: root.editFinished()
                }
            }
        }
    }

    Rectangle {
        id: addMenu
        x: Math.max(20, toolbar.x + typePicker.x)
        y: toolbar.y + toolbar.height + 8
        width: 220
        height: Math.min(300, root.widgetTypes.length * 38 + 12)
        radius: 14
        color: Services.ShellConfig.bgPrimary
        border.width: 1
        border.color: Services.ShellConfig.borderSubtle
        visible: root.active && root.addMenuOpen
        z: 110

        Column {
            anchors.fill: parent
            anchors.margins: 6
            spacing: 2

            Repeater {
                model: root.widgetTypes

                delegate: Rectangle {
                    required property var modelData
                    width: parent.width
                    height: 34
                    radius: 8
                    color: root.selectedWidgetType === modelData.id
                        ? Services.ShellConfig.accentWithAlpha(0.14) : "transparent"

                    Text {
                        anchors.fill: parent
                        anchors.leftMargin: 10
                        verticalAlignment: Text.AlignVCenter
                        text: modelData.label
                        color: root.selectedWidgetType === modelData.id
                            ? Services.ShellConfig.accentColor : Services.ShellConfig.textPrimary
                        font.family: "Red Hat Text"
                        font.pixelSize: 10
                    }

                    MouseArea {
                        anchors.fill: parent
                        onClicked: {
                            root.selectedWidgetType = modelData.id;
                            root.addMenuOpen = false;
                        }
                    }
                }
            }
        }
    }

    Rectangle {
        id: settingsPopover
        width: 300
        height: 122
        radius: 14
        color: Services.ShellConfig.bgPrimary
        border.width: 1
        border.color: Services.ShellConfig.borderSubtle
        anchors.top: toolbar.bottom
        anchors.horizontalCenter: toolbar.horizontalCenter
        anchors.topMargin: 8
        visible: root.active && root.settingsPopoverOpen && root.selectedWidget
        z: 110

        Column {
            anchors.fill: parent
            anchors.margins: 10
            spacing: 8

            Row {
                width: parent.width
                height: 26
                spacing: 6

                Text {
                    width: 70
                    height: parent.height
                    verticalAlignment: Text.AlignVCenter
                    text: "Ancho"
                    color: Services.ShellConfig.textSecondary
                    font.family: "Red Hat Text"
                    font.pixelSize: 10
                }
                Rectangle {
                    width: 30
                    height: 26
                    radius: 7
                    color: Services.ShellConfig.bgCard
                    Text { anchors.centerIn: parent; text: "−"; color: Services.ShellConfig.textPrimary }
                    MouseArea {
                        anchors.fill: parent
                        onClicked: root.adjustSize("width", -16)
                    }
                }
                Text {
                    width: 48
                    height: parent.height
                    verticalAlignment: Text.AlignVCenter
                    horizontalAlignment: Text.AlignHCenter
                    text: root.selectedWidget ? Math.round(root.selectedWidget.width) + " px" : ""
                    color: Services.ShellConfig.accentColor
                    font.family: "Red Hat Mono"
                    font.pixelSize: 9
                }
                Rectangle {
                    width: 30
                    height: 26
                    radius: 7
                    color: Services.ShellConfig.bgCard
                    Text { anchors.centerIn: parent; text: "+"; color: Services.ShellConfig.textPrimary }
                    MouseArea {
                        anchors.fill: parent
                        onClicked: root.adjustSize("width", 16)
                    }
                }
                Rectangle {
                    visible: root.selectedWidget
                        && (root.selectedWidget.type === "dot-clock"
                            || root.selectedWidget.type === "depth-clock")
                    width: 58
                    height: 26
                    radius: 7
                    color: Services.ShellConfig.accentWithAlpha(0.14)
                    Text {
                        anchors.centerIn: parent
                        text: root.selectedWidget
                            && root.selectedWidget.use24Hour === false ? "12 h" : "24 h"
                        color: Services.ShellConfig.accentColor
                        font.family: "Red Hat Mono"
                        font.pixelSize: 9
                    }
                    MouseArea {
                        anchors.fill: parent
                        onClicked: root.toggleClockFormat()
                    }
                }
            }

            Row {
                width: parent.width
                height: 26
                spacing: 6

                Text {
                    width: 70
                    height: parent.height
                    verticalAlignment: Text.AlignVCenter
                    text: "Alto"
                    color: Services.ShellConfig.textSecondary
                    font.family: "Red Hat Text"
                    font.pixelSize: 10
                }
                Rectangle {
                    width: 30
                    height: 26
                    radius: 7
                    color: Services.ShellConfig.bgCard
                    Text { anchors.centerIn: parent; text: "−"; color: Services.ShellConfig.textPrimary }
                    MouseArea {
                        anchors.fill: parent
                        onClicked: root.adjustSize("height", -16)
                    }
                }
                Text {
                    width: 48
                    height: parent.height
                    verticalAlignment: Text.AlignVCenter
                    horizontalAlignment: Text.AlignHCenter
                    text: root.selectedWidget
                        ? Math.round(root.selectedWidget.height) + " px" : ""
                    color: Services.ShellConfig.accentColor
                    font.family: "Red Hat Mono"
                    font.pixelSize: 9
                }
                Rectangle {
                    width: 30
                    height: 26
                    radius: 7
                    color: Services.ShellConfig.bgCard
                    Text { anchors.centerIn: parent; text: "+"; color: Services.ShellConfig.textPrimary }
                    MouseArea {
                        anchors.fill: parent
                        onClicked: root.adjustSize("height", 16)
                    }
                }
            }

            Row {
                width: parent.width
                height: 26
                spacing: 6

                Text {
                    width: 70
                    height: parent.height
                    verticalAlignment: Text.AlignVCenter
                    text: "Fondo"
                    color: Services.ShellConfig.textSecondary
                    font.family: "Red Hat Text"
                    font.pixelSize: 10
                }
                Rectangle {
                    width: 30
                    height: 26
                    radius: 7
                    color: Services.ShellConfig.bgCard
                    Text { anchors.centerIn: parent; text: "−"; color: Services.ShellConfig.textPrimary }
                    MouseArea {
                        anchors.fill: parent
                        onClicked: root.adjustOpacity(-0.05)
                    }
                }
                Rectangle {
                    width: 124
                    height: 6
                    anchors.verticalCenter: parent.verticalCenter
                    radius: 3
                    color: Services.ShellConfig.borderSubtle
                    Rectangle {
                        width: parent.width * (root.selectedWidget
                            ? Number(root.selectedWidget.backgroundOpacity === undefined
                                ? 0.92 : root.selectedWidget.backgroundOpacity) : 0.92)
                        height: parent.height
                        radius: 3
                        color: Services.ShellConfig.accentColor
                    }
                }
                Rectangle {
                    width: 30
                    height: 26
                    radius: 7
                    color: Services.ShellConfig.bgCard
                    Text { anchors.centerIn: parent; text: "+"; color: Services.ShellConfig.textPrimary }
                    MouseArea {
                        anchors.fill: parent
                        onClicked: root.adjustOpacity(0.05)
                    }
                }
            }
        }
    }
}
