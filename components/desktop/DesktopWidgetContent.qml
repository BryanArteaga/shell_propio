import QtQuick
import Quickshell
import ".." as Components
import "../../services" as Services

Item {
    id: root

    property string widgetType: ""
    property var widgetData: ({})
    property var mediaService: null
    property var systemMetrics: null
    property var weatherService: null
    property var player: root.mediaService ? root.mediaService.activePlayer : null
    property real progress: root.player && root.player.length > 0
        ? Math.max(0, Math.min(1, root.player.position / root.player.length)) : 0
    property date currentDate: new Date()
    property date calendarMonth: new Date()

    function updateClock() {
        root.currentDate = new Date();
    }

    function monthTitle(date) {
        const names = [
            "Enero", "Febrero", "Marzo", "Abril", "Mayo", "Junio",
            "Julio", "Agosto", "Septiembre", "Octubre", "Noviembre", "Diciembre"
        ];
        return names[date.getMonth()] + " " + date.getFullYear();
    }

    function spanishDate(date) {
        const weekdays = [
            "domingo", "lunes", "martes", "miércoles",
            "jueves", "viernes", "sábado"
        ];
        const months = [
            "enero", "febrero", "marzo", "abril", "mayo", "junio",
            "julio", "agosto", "septiembre", "octubre", "noviembre", "diciembre"
        ];
        return weekdays[date.getDay()] + ", " + date.getDate()
            + " de " + months[date.getMonth()];
    }

    function spanishDateLine(date) {
        const weekdays = [
            "domingo", "lunes", "martes", "miércoles",
            "jueves", "viernes", "sábado"
        ];
        const months = [
            "enero", "febrero", "marzo", "abril", "mayo", "junio",
            "julio", "agosto", "septiembre", "octubre", "noviembre", "diciembre"
        ];
        const thursday = new Date(Date.UTC(date.getFullYear(), date.getMonth(),
            date.getDate()));
        thursday.setUTCDate(thursday.getUTCDate()
            + 3 - ((thursday.getUTCDay() + 6) % 7));
        const yearStart = new Date(Date.UTC(thursday.getUTCFullYear(), 0, 1));
        const week = Math.ceil(((thursday - yearStart) / 86400000 + 1) / 7);
        return weekdays[date.getDay()].toUpperCase() + " · " + date.getDate()
            + " " + months[date.getMonth()].toUpperCase()
            + " · SEMANA " + week;
    }

    function monthCell(index) {
        const firstWeekday = (new Date(root.calendarMonth.getFullYear(),
            root.calendarMonth.getMonth(), 1).getDay() + 6) % 7;
        return index - firstWeekday + 1;
    }

    function changeMonth(delta) {
        const month = new Date(root.calendarMonth);
        month.setMonth(month.getMonth() + delta);
        root.calendarMonth = month;
    }

    function metricValue(name) {
        if (!root.systemMetrics)
            return 0;
        if (name === "RAM")
            return root.systemMetrics.memoryPercent;
        if (name === "BAT")
            return root.systemMetrics.batteryPercent;
        if (name === "TEMP")
            return Math.max(0, Math.min(100, root.systemMetrics.temperatureC));
        return root.systemMetrics.cpuPercent;
    }

    function metricLabel(name) {
        if (name === "TEMP")
            return root.systemMetrics && root.systemMetrics.temperatureC >= 0
                ? Math.round(root.systemMetrics.temperatureC) + "°" : "—";
        return Math.round(root.metricValue(name)) + "%";
    }

    function playerArtwork() {
        return root.player && root.mediaService
            ? root.mediaService.artworkUrl(root.player) : "";
    }

    function requestArtwork() {
        if (root.player && root.mediaService)
            root.mediaService.requestArtwork(root.player);
    }

    Component.onCompleted: {
        root.calendarMonth = new Date(root.currentDate.getFullYear(),
            root.currentDate.getMonth(), 1);
        root.requestArtwork();
    }

    onPlayerChanged: root.requestArtwork()

    Connections {
        target: root
        function onProgressChanged() {
            progressCanvas.requestPaint();
        }
    }

    Connections {
        target: root.player
        function onTrackArtUrlChanged() {
            root.requestArtwork();
        }
        function onPositionChanged() {
            if (root.player && root.player.length > 0)
                progressCanvas.requestPaint();
        }
    }

    SystemClock {
        id: clock
        precision: root.widgetData.showSeconds ? SystemClock.Seconds : SystemClock.Minutes
    }

    Timer {
        interval: root.widgetType === "greeting" ? 1000 : 60000
        running: root.widgetType === "greeting" || root.widgetType === "calendar"
        repeat: true
        onTriggered: root.updateClock()
    }

    Column {
        anchors.fill: parent
        anchors.margins: Math.max(12, Math.min(24, Math.min(root.width, root.height) * 0.07))
        spacing: root.height < 140 ? 4 : 8
        visible: root.widgetType === "depth-clock" || root.widgetType === "greeting"

        Text {
            width: parent.width
            text: root.widgetType === "depth-clock" ? "DEPTH CLOCK" : "ESCRITORIO"
            color: Services.ShellConfig.accentColor
            font.family: "Red Hat Mono"
            font.pixelSize: 10
            font.weight: Font.Bold
            font.letterSpacing: 2
        }

        Text {
            width: parent.width
            text: Qt.formatDateTime(clock.date,
                root.widgetData.use24Hour === false
                    ? (root.widgetData.showSeconds ? "h:mm:ss AP" : "h:mm AP")
                    : (root.widgetData.showSeconds ? "HH:mm:ss" : "HH:mm"))
            color: Services.ShellConfig.textPrimary
            font.family: "Red Hat Text"
            font.pixelSize: Math.max(18, Math.min(76,
                (root.height - (root.widgetType === "greeting" ? 96 : 64)) * 0.65,
                root.width * 0.22))
            font.weight: Font.Light
            font.letterSpacing: -2
            elide: Text.ElideRight
        }

        Text {
            width: parent.width
            text: root.spanishDate(clock.date).toUpperCase()
            color: Services.ShellConfig.textSecondary
            font.family: "Red Hat Mono"
            font.pixelSize: 10
            font.letterSpacing: 1.2
            elide: Text.ElideRight
        }

        Text {
            visible: root.widgetType === "greeting"
            width: parent.width
            text: {
                const hour = root.currentDate.getHours();
                return hour < 12 ? "Buenos días."
                    : (hour < 19 ? "Buenas tardes." : "Buenas noches.");
            }
            color: Services.ShellConfig.textPrimary
            font.family: "Red Hat Text"
            font.pixelSize: Math.max(14, Math.min(21, root.height * 0.13))
            font.weight: Font.Medium
            elide: Text.ElideRight
        }
    }

    Item {
        anchors.fill: parent
        visible: root.widgetType === "dot-clock"
        Column {
            anchors.centerIn: parent
            width: Math.min(parent.width, parent.height * 25 / 9)
            spacing: 8
            Components.DotMatrixText {
                id: dotClock
                width: parent.width
                height: Math.min(root.height * 0.62, width * 7 / 25)
                text: Qt.formatDateTime(clock.date,
                    root.widgetData.use24Hour === false ? "h:mm" : "HH:mm")
                maxDotSize: 24
                color: Services.ShellConfig.textPrimary
            }
            Text {
                width: parent.width
                horizontalAlignment: Text.AlignHCenter
                text: root.spanishDateLine(clock.date)
                color: Services.ShellConfig.textSecondary
                font.family: "Red Hat Mono"
                font.pixelSize: Math.min(11, root.height * 0.07)
                font.letterSpacing: 0.4
                opacity: 0.75
                elide: Text.ElideRight
            }
        }
    }

    Item {
        anchors.fill: parent
        visible: root.widgetType === "weather"

        Text {
            anchors.left: parent.left
            anchors.top: parent.top
            text: "CLIMA"
            color: Services.ShellConfig.textSecondary
            font.family: "Red Hat Mono"
            font.pixelSize: 10
            font.weight: Font.Bold
            font.letterSpacing: 1.5
        }
        Text {
            anchors.centerIn: parent
            anchors.verticalCenterOffset: -10
            text: root.weatherService && root.weatherService.ready
                ? Math.round(root.weatherService.temperatureC) + "°"
                : (root.weatherService && root.weatherService.loading ? "…" : "—")
            color: Services.ShellConfig.textPrimary
            font.family: "Red Hat Text"
            font.pixelSize: Math.max(16, Math.min(parent.width * 0.32, (parent.height - 56) * 0.55))
            font.weight: Font.Light
        }
        Text {
            anchors.top: parent.top
            anchors.right: parent.right
            text: {
                const code = root.weatherService
                    ? Number(root.weatherService.conditionCode) : 0;
                return code === 113 ? "☀" : (code < 200 ? "☁"
                    : (code < 400 ? "☂" : (code < 700 ? "❄" : "☁")));
            }
            color: Services.ShellConfig.accentColor
            font.pixelSize: 22
        }
        Column {
            width: parent.width - 16
            anchors.horizontalCenter: parent.horizontalCenter
            anchors.bottom: parent.bottom
            spacing: 3
            Text {
                width: parent.width
                horizontalAlignment: Text.AlignHCenter
                text: root.weatherService && root.weatherService.ready
                    ? root.weatherService.description : "Clima no disponible"
                color: Services.ShellConfig.textPrimary
                font.family: "Red Hat Text"
                font.pixelSize: 11
                elide: Text.ElideRight
            }
            Text {
                width: parent.width
                horizontalAlignment: Text.AlignHCenter
                text: root.weatherService && root.weatherService.ready
                    ? "Sensación " + Math.round(root.weatherService.feelsLikeC) + "° · "
                        + root.weatherService.humidity + "% humedad"
                    : (root.weatherService && root.weatherService.loading
                        ? "Consultando wttr.in" : "Revisa ubicación o conexión")
                color: Services.ShellConfig.textSecondary
                font.family: "Red Hat Mono"
                font.pixelSize: 8
                elide: Text.ElideRight
            }
        }
    }

    Item {
        anchors.fill: parent
        visible: root.widgetType === "calendar"

        Column {
            id: calendarColumn
            anchors.fill: parent
            spacing: 8

            Row {
                width: parent.width
                height: 28
                Text {
                    width: parent.width - 56
                    height: parent.height
                    verticalAlignment: Text.AlignVCenter
                    text: root.monthTitle(root.calendarMonth)
                    color: Services.ShellConfig.textPrimary
                    font.family: "Red Hat Text"
                    font.pixelSize: 15
                    font.weight: Font.DemiBold
                    elide: Text.ElideRight
                }
                Repeater {
                    model: [-1, 1]
                    delegate: Text {
                        required property int modelData
                        width: 28
                        height: 28
                        horizontalAlignment: Text.AlignHCenter
                        verticalAlignment: Text.AlignVCenter
                        text: modelData < 0 ? "‹" : "›"
                        color: Services.ShellConfig.accentColor
                        font.pixelSize: 22
                        MouseArea {
                            anchors.fill: parent
                            onClicked: root.changeMonth(modelData)
                        }
                    }
                }
            }
            Grid {
                id: calendarGrid
                width: parent.width
                columns: 7
                rowSpacing: 3
                columnSpacing: 2
                Repeater {
                    model: 49
                    delegate: Item {
                        required property int index
                        width: (calendarGrid.width - calendarGrid.columnSpacing * 6) / 7
                        height: Math.max(12,
                            (calendarColumn.height - calendarColumn.spacing - 28
                                - calendarGrid.rowSpacing * 6) / 7)
                        readonly property int dayIndex: index - 7
                        readonly property int day: root.monthCell(dayIndex)
                        readonly property bool inMonth: index < 7
                            || (day >= 1 && day <= new Date(root.calendarMonth.getFullYear(),
                                root.calendarMonth.getMonth() + 1, 0).getDate())

                        Rectangle {
                            visible: parent.index >= 7 && parent.inMonth
                                && parent.day === root.currentDate.getDate()
                                && root.calendarMonth.getMonth() === root.currentDate.getMonth()
                                && root.calendarMonth.getFullYear() === root.currentDate.getFullYear()
                            width: Math.min(parent.width, parent.height) - 2
                            height: width
                            radius: width / 2
                            anchors.centerIn: parent
                            color: Services.ShellConfig.accentColor
                        }
                        Text {
                            anchors.fill: parent
                            horizontalAlignment: Text.AlignHCenter
                            verticalAlignment: Text.AlignVCenter
                            text: parent.index < 7
                                ? ["L", "M", "X", "J", "V", "S", "D"][parent.index]
                                : (parent.inMonth ? String(parent.day) : "")
                            color: parent.index < 7 ? Services.ShellConfig.accentColor
                                : (parent.day === root.currentDate.getDate()
                                    && root.calendarMonth.getMonth() === root.currentDate.getMonth()
                                    && root.calendarMonth.getFullYear() === root.currentDate.getFullYear()
                                    ? Services.ShellConfig.textOnPrimary
                                    : Services.ShellConfig.textPrimary)
                            font.family: "Red Hat Mono"
                            font.pixelSize: parent.index < 7 ? 9 : 10
                            font.weight: parent.index < 7 ? Font.Bold : Font.Normal
                        }
                    }
                }
            }
        }
    }

    Item {
        anchors.fill: parent
        visible: root.widgetType === "dial"

        Canvas {
            id: singleDial
            width: Math.min(parent.width, parent.height) * 0.68
            height: width
            anchors.centerIn: parent
            onPaint: {
                const context = getContext("2d");
                context.clearRect(0, 0, width, height);
                const center = width / 2;
                const radius = width * 0.42;
                const value = Math.max(0, Math.min(100, root.metricValue("CPU")));
                context.lineWidth = Math.max(7, width * 0.07);
                context.lineCap = "round";
                context.beginPath();
                context.strokeStyle = String(Services.ShellConfig.bgHover);
                context.arc(center, center, radius, -Math.PI * 0.75, Math.PI * 0.75);
                context.stroke();
                context.beginPath();
                context.strokeStyle = String(Services.ShellConfig.accentColor);
                context.arc(center, center, radius, -Math.PI * 0.75,
                    -Math.PI * 0.75 + Math.PI * 1.5 * value / 100);
                context.stroke();
            }
            Connections {
                target: root.systemMetrics
                function onCpuPercentChanged() { singleDial.requestPaint(); }
            }
            Connections {
                target: Services.ShellConfig
                function onAccentColorChanged() { singleDial.requestPaint(); }
                function onBgHoverChanged() { singleDial.requestPaint(); }
            }
        }
        Column {
            anchors.centerIn: parent
            spacing: 1
            Text {
                anchors.horizontalCenter: parent.horizontalCenter
                text: Math.round(root.metricValue("CPU")) + "%"
                color: Services.ShellConfig.textPrimary
                font.family: "Red Hat Text"
                font.pixelSize: Math.max(10, Math.round(singleDial.width * 0.22))
                font.weight: Font.DemiBold
            }
            Text {
                anchors.horizontalCenter: parent.horizontalCenter
                text: "CPU"
                color: Services.ShellConfig.textSecondary
                font.family: "Red Hat Mono"
                font.pixelSize: Math.max(7, Math.round(singleDial.width * 0.08))
            }
        }
    }

    Grid {
        id: systemGrid
        anchors.fill: parent
        anchors.margins: 12
        columns: root.width > root.height * 1.3 ? 3 : 1
        rowSpacing: 8
        columnSpacing: 8
        visible: root.widgetType === "system"

        Repeater {
            model: ["CPU", "RAM", "TEMP"]
            delegate: Item {
                id: metricGauge
                required property string modelData
                width: parent.columns === 3
                    ? (parent.width - parent.columnSpacing * 2) / 3 : parent.width
                height: parent.columns === 3
                    ? parent.height : (parent.height - parent.rowSpacing * 2) / 3
                Canvas {
                    id: gaugeCanvas
                    width: Math.min(metricGauge.width - 8,
                        metricGauge.height * (systemGrid.columns === 3 ? 0.64 : 0.92))
                    height: width
                    anchors.horizontalCenter: parent.horizontalCenter
                    anchors.verticalCenter: parent.verticalCenter
                    onPaint: {
                        const context = getContext("2d");
                        context.clearRect(0, 0, width, height);
                        const center = width / 2;
                        const radius = width * 0.42;
                        const raw = metricGauge.modelData === "TEMP"
                            ? Math.max(0, Math.min(100, root.metricValue("TEMP")))
                            : Math.max(0, Math.min(100,
                                root.metricValue(metricGauge.modelData)));
                        context.lineWidth = Math.max(5, width * 0.07);
                        context.lineCap = "round";
                        context.beginPath();
                        context.strokeStyle = String(Services.ShellConfig.bgHover);
                        context.arc(center, center, radius, -Math.PI * 0.75, Math.PI * 0.75);
                        context.stroke();
                        context.beginPath();
                        context.strokeStyle = String(Services.ShellConfig.accentColor);
                        context.arc(center, center, radius, -Math.PI * 0.75,
                            -Math.PI * 0.75 + Math.PI * 1.5 * raw / 100);
                        context.stroke();
                    }
                    Connections {
                        target: root.systemMetrics
                        function onCpuPercentChanged() { gaugeCanvas.requestPaint(); }
                        function onMemoryPercentChanged() { gaugeCanvas.requestPaint(); }
                        function onTemperatureCChanged() { gaugeCanvas.requestPaint(); }
                    }
                    Connections {
                        target: Services.ShellConfig
                        function onAccentColorChanged() { gaugeCanvas.requestPaint(); }
                        function onBgHoverChanged() { gaugeCanvas.requestPaint(); }
                    }
                    Column {
                        anchors.centerIn: parent
                        spacing: 2
                        Text {
                            anchors.horizontalCenter: parent.horizontalCenter
                            text: root.metricLabel(metricGauge.modelData)
                            color: Services.ShellConfig.textPrimary
                            font.family: "Red Hat Text"
                            font.pixelSize: Math.max(8, gaugeCanvas.width * 0.18)
                            font.weight: Font.DemiBold
                        }
                        Text {
                            anchors.horizontalCenter: parent.horizontalCenter
                            text: metricGauge.modelData
                            color: Services.ShellConfig.textSecondary
                            font.family: "Red Hat Mono"
                            font.pixelSize: 8
                        }
                    }
                }
            }
        }
    }

    Item {
        anchors.fill: parent
        visible: root.widgetType === "media"

        readonly property bool wideLayout: root.width > root.height * 1.3

        Rectangle {
            id: cover
            width: parent.wideLayout
                ? Math.min(parent.height - 24, 108)
                : Math.min(parent.width * 0.3, parent.height * 0.3, 72)
            height: width
            radius: 12
            anchors.left: parent.wideLayout ? parent.left : undefined
            anchors.leftMargin: 12
            anchors.top: parent.wideLayout ? undefined : parent.top
            anchors.topMargin: 10
            anchors.horizontalCenter: parent.wideLayout ? undefined : parent.horizontalCenter
            anchors.verticalCenter: parent.wideLayout ? parent.verticalCenter : undefined
            color: Services.ShellConfig.bgHover
            clip: true
            Image {
                anchors.fill: parent
                source: root.playerArtwork()
                sourceSize: Qt.size(
                    Math.max(1, Math.ceil(width * Screen.devicePixelRatio)),
                    Math.max(1, Math.ceil(height * Screen.devicePixelRatio)))
                fillMode: Image.PreserveAspectCrop
                asynchronous: true
                cache: true
            }
            Text {
                anchors.centerIn: parent
                visible: !root.player || !root.playerArtwork()
                text: "♫"
                color: Services.ShellConfig.accentColor
                font.pixelSize: 30
            }
        }

        Column {
            anchors.left: parent.wideLayout ? cover.right : parent.left
            anchors.right: parent.right
            anchors.top: parent.wideLayout ? undefined : cover.bottom
            anchors.topMargin: parent.wideLayout ? 0 : 6
            anchors.verticalCenter: parent.wideLayout ? parent.verticalCenter : undefined
            anchors.leftMargin: parent.wideLayout ? 12 : 10
            anchors.rightMargin: 12
            spacing: Math.max(3, Math.min(5, root.height * 0.025))

            Text {
                width: parent.width
                text: root.player && root.player.trackTitle
                    ? root.player.trackTitle : "Sin reproducción activa"
                color: Services.ShellConfig.textPrimary
                font.family: "Red Hat Text"
                font.pixelSize: Math.min(13, root.height * 0.09)
                font.weight: Font.DemiBold
                elide: Text.ElideRight
            }
            Text {
                width: parent.width
                text: root.player ? (root.player.trackArtist || "MPRIS") : "Reproductor multimedia"
                color: Services.ShellConfig.textSecondary
                font.family: "Red Hat Text"
                font.pixelSize: Math.min(10, root.height * 0.07)
                elide: Text.ElideRight
            }
            Canvas {
                id: progressCanvas
                width: parent.width
                height: 5
                onWidthChanged: requestPaint()
                onPaint: {
                    const context = getContext("2d");
                    context.clearRect(0, 0, width, height);
                    context.fillStyle = String(Services.ShellConfig.bgHover);
                    context.fillRect(0, 0, width, height);
                    context.fillStyle = String(Services.ShellConfig.accentColor);
                    context.fillRect(0, 0, width * root.progress, height);
                }
                Connections {
                    target: Services.ShellConfig
                    function onAccentColorChanged() { progressCanvas.requestPaint(); }
                    function onBgHoverChanged() { progressCanvas.requestPaint(); }
                }
                MouseArea {
                    anchors.fill: parent
                    enabled: Boolean(root.player && root.player.canSeek
                        && root.player.length > 0)
                    onClicked: mouse => {
                        root.player.position = Math.max(0, Math.min(1, mouse.x / width))
                            * root.player.length;
                    }
                }
            }
            Row {
                anchors.horizontalCenter: parent.horizontalCenter
                spacing: Math.min(22, root.width * 0.05)
                Repeater {
                    model: [
                        { icon: "‹", action: "previous",
                            enabled: Boolean(root.player && root.player.canGoPrevious) },
                        { icon: root.player && root.player.isPlaying ? "Ⅱ" : "▶",
                            action: "toggle",
                            enabled: Boolean(root.player && root.player.canTogglePlaying) },
                        { icon: "›", action: "next",
                            enabled: Boolean(root.player && root.player.canGoNext) }
                    ]
                    delegate: Rectangle {
                        required property var modelData
                        property bool hovered: false
                        width: 30
                        height: 28
                        radius: 7
                        color: hovered
                            ? Services.ShellConfig.accentWithAlpha(0.15) : "transparent"
                        opacity: modelData.enabled ? 1 : 0.4
                        Text {
                            anchors.centerIn: parent
                            text: modelData.icon
                            color: modelData.action === "toggle"
                                ? Services.ShellConfig.accentColor
                                : Services.ShellConfig.textPrimary
                            font.pixelSize: modelData.action === "toggle" ? 19 : 17
                        }
                        MouseArea {
                            anchors.fill: parent
                            enabled: modelData.enabled
                            hoverEnabled: true
                            onEntered: parent.hovered = true
                            onExited: parent.hovered = false
                            onClicked: {
                                if (modelData.action === "previous")
                                    root.player.previous();
                                else if (modelData.action === "next")
                                    root.player.next();
                                else
                                    root.player.togglePlaying();
                            }
                        }
                    }
                }
            }
        }
    }
}
