import QtQuick
import QtQuick.Effects
import QtQuick.Layouts
import "../../services" as Services
import "../widget_editor" as WidgetEditor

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
        widgetCanvas.updateInteractiveFrames();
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
        widgetCanvas.requestPaint();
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

    onGridVisibleChanged: widgetCanvas.requestPaint()
    onGridStepChanged: widgetCanvas.requestPaint()
    onVerticalGuideActiveChanged: widgetCanvas.requestPaint()
    onHorizontalGuideActiveChanged: widgetCanvas.requestPaint()

    Connections {
        target: Services.ShellConfig
        function onAccentColorChanged() {
            widgetCanvas.requestPaint();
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

    WidgetEditor.WidgetCanvas {
        id: widgetCanvas
        anchors.fill: parent
        editor: root
        onInteractiveFramesChanged: (media, calendar) => {
            root.mediaFrame = media;
            root.calendarFrame = calendar;
        }
    }

    WidgetEditor.EditorToolbar {
        anchors.fill: parent
        editor: root
    }

}
