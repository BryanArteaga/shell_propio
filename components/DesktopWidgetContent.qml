import QtQuick
import Quickshell
import "../services" as Services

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

    function dotPattern(character) {
        switch (character) {
        case "0": return "01110100011001110101110011000101110";
        case "1": return "00100011000010000100001000010001110";
        case "2": return "01110100010000100010001000100011111";
        case "3": return "11110000010000101110000010000111110";
        case "4": return "00010001100101010010111110001000010";
        case "5": return "11111100001000011110000010000111110";
        case "6": return "01110100001000011110100011000101110";
        case "7": return "11111000010001000100010000100001000";
        case "8": return "01110100011000101110100011000101110";
        case "9": return "01110100011000101111000010000101110";
        case ":": return "00000001000001000000001000001000000";
        default: return "00000000000000000000000000000000000";
        }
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
        spacing: 8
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
            font.pixelSize: Math.min(76, root.height * 0.43)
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
            font.pixelSize: 21
            font.weight: Font.Medium
        }
    }

    Item {
        anchors.fill: parent
        visible: root.widgetType === "dot-clock"
        Column {
            anchors.centerIn: parent
            width: parent.width
            spacing: 12
            Text {
                anchors.horizontalCenter: parent.horizontalCenter
                text: "HORA LOCAL"
                color: Services.ShellConfig.accentColor
                font.family: "Red Hat Mono"
                font.pixelSize: 10
                font.weight: Font.Bold
                font.letterSpacing: 2
            }
            Row {
                id: dotClock
                anchors.horizontalCenter: parent.horizontalCenter
                spacing: dotSize * 0.4
                readonly property real dotSize: Math.min(12, parent.width / 29)
                readonly property string digits: Qt.formatDateTime(clock.date,
                    root.widgetData.use24Hour === false ? "h:mm" : "HH:mm")
                Repeater {
                    model: dotClock.digits.length
                    delegate: Item {
                        id: dotDigit
                        required property int index
                        readonly property string character: dotClock.digits.charAt(index)
                        readonly property string pattern: root.dotPattern(character)
                        width: (character === ":" ? 3 : 5) * dotClock.dotSize
                        height: 7 * dotClock.dotSize
                        Repeater {
                            model: 35
                            delegate: Rectangle {
                                required property int index
                                readonly property int row: Math.floor(index / 5)
                                readonly property int column: index % 5
                                width: dotClock.dotSize * 0.5
                                height: width
                                radius: width / 2
                                x: column * dotClock.dotSize
                                    + (dotClock.dotSize - width) / 2
                                y: row * dotClock.dotSize
                                    + (dotClock.dotSize - height) / 2
                                visible: dotDigit.pattern.charAt(index) === "1"
                                color: dotDigit.character === ":"
                                    ? Services.ShellConfig.accentColor
                                    : Services.ShellConfig.textPrimary
                            }
                        }
                    }
                }
            }
            Text {
                anchors.horizontalCenter: parent.horizontalCenter
                text: root.spanishDate(clock.date).toUpperCase()
                color: Services.ShellConfig.textSecondary
                font.family: "Red Hat Mono"
                font.pixelSize: 9
                font.letterSpacing: 1.1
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
            font.pixelSize: Math.min(parent.width, parent.height) * 0.36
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
            anchors.horizontalCenter: parent.horizontalCenter
            anchors.bottom: parent.bottom
            spacing: 3
            Text {
                anchors.horizontalCenter: parent.horizontalCenter
                text: root.weatherService && root.weatherService.ready
                    ? root.weatherService.description : "Clima no disponible"
                color: Services.ShellConfig.textPrimary
                font.family: "Red Hat Text"
                font.pixelSize: 11
                elide: Text.ElideRight
            }
            Text {
                anchors.horizontalCenter: parent.horizontalCenter
                text: root.weatherService && root.weatherService.ready
                    ? "Sensación " + Math.round(root.weatherService.feelsLikeC) + "° · "
                        + root.weatherService.humidity + "% humedad"
                    : (root.weatherService && root.weatherService.loading
                        ? "Consultando wttr.in" : "Revisa ubicación o conexión")
                color: Services.ShellConfig.textSecondary
                font.family: "Red Hat Mono"
                font.pixelSize: 8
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
                        height: Math.max(18,
                            (calendarColumn.height - calendarColumn.spacing - 28) / 7)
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
                font.pixelSize: 25
                font.weight: Font.DemiBold
            }
            Text {
                anchors.horizontalCenter: parent.horizontalCenter
                text: "CPU"
                color: Services.ShellConfig.textSecondary
                font.family: "Red Hat Mono"
                font.pixelSize: 9
            }
        }
    }

    Row {
        anchors.fill: parent
        anchors.margins: 12
        spacing: 8
        visible: root.widgetType === "system"

        Repeater {
            model: ["CPU", "RAM", "TEMP"]
            delegate: Item {
                id: metricGauge
                required property string modelData
                width: (parent.width - parent.spacing * 2) / 3
                height: parent.height
                Canvas {
                    id: gaugeCanvas
                    width: Math.min(metricGauge.width - 8, metricGauge.height * 0.64)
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
                            font.pixelSize: Math.max(11, gaugeCanvas.width * 0.18)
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

        Rectangle {
            id: cover
            width: Math.min(parent.height - 24, 108)
            height: width
            radius: 12
            anchors.left: parent.left
            anchors.leftMargin: 12
            anchors.verticalCenter: parent.verticalCenter
            color: Services.ShellConfig.bgHover
            clip: true
            Image {
                anchors.fill: parent
                source: root.playerArtwork()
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
            anchors.left: cover.right
            anchors.right: parent.right
            anchors.verticalCenter: parent.verticalCenter
            anchors.leftMargin: 12
            anchors.rightMargin: 12
            spacing: 5

            Text {
                width: parent.width
                text: root.player && root.player.trackTitle
                    ? root.player.trackTitle : "Sin reproducción activa"
                color: Services.ShellConfig.textPrimary
                font.family: "Red Hat Text"
                font.pixelSize: 13
                font.weight: Font.DemiBold
                elide: Text.ElideRight
            }
            Text {
                width: parent.width
                text: root.player ? (root.player.trackArtist || "MPRIS") : "Reproductor multimedia"
                color: Services.ShellConfig.textSecondary
                font.family: "Red Hat Text"
                font.pixelSize: 10
                elide: Text.ElideRight
            }
            Canvas {
                id: progressCanvas
                width: parent.width
                height: 5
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
                    enabled: Boolean(root.player && root.player.length > 0)
                    onClicked: mouse => {
                        root.player.position = Math.max(0, Math.min(1, mouse.x / width))
                            * root.player.length;
                    }
                }
            }
            Row {
                anchors.horizontalCenter: parent.horizontalCenter
                spacing: 22
                Repeater {
                    model: [
                        { icon: "‹", action: "previous" },
                        { icon: root.player && root.player.isPlaying ? "Ⅱ" : "▶",
                            action: "toggle" },
                        { icon: "›", action: "next" }
                    ]
                    delegate: Text {
                        required property var modelData
                        text: modelData.icon
                        color: modelData.action === "toggle"
                            ? Services.ShellConfig.accentColor
                            : Services.ShellConfig.textPrimary
                        font.pixelSize: modelData.action === "toggle" ? 19 : 17
                        MouseArea {
                            anchors.fill: parent
                            anchors.margins: -6
                            enabled: Boolean(root.player)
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
