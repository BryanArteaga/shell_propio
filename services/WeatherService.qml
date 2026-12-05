import QtQuick
import Quickshell.Io

Item {
    id: root

    property string location: "auto:ip"
    property string description: ""
    property string conditionCode: ""
    property real temperatureC: 0
    property real feelsLikeC: 0
    property int humidity: 0
    property bool ready: false
    property bool loading: false
    property bool refreshPending: false
    property date updatedAt: new Date(0)

    function refresh() {
        if (root.loading) {
            root.refreshPending = true;
            return;
        }
        root.refreshPending = false;
        root.loading = true;
        weatherQuery.command = [
            "curl", "--silent", "--show-error", "--fail", "--location",
            "--max-time", "15",
            "https://wttr.in/" + encodeURIComponent(root.location || "auto:ip") + "?format=j1"
        ];
        weatherQuery.running = true;
    }

    function acceptWeather(data) {
        try {
            const current = JSON.parse(data).current_condition[0];
            const temperature = Number(current.temp_C);
            const feelsLike = Number(current.FeelsLikeC);
            const humidityValue = Number(current.humidity);
            if (!Number.isFinite(temperature) || !Number.isFinite(feelsLike)
                    || !Number.isFinite(humidityValue) || !current.weatherDesc
                    || !current.weatherDesc[0] || !current.weatherDesc[0].value) {
                console.warn("WeatherService: response is missing current conditions");
                return;
            }
            root.temperatureC = temperature;
            root.feelsLikeC = feelsLike;
            root.humidity = humidityValue;
            root.description = current.weatherDesc[0].value;
            root.conditionCode = String(current.weatherCode || "");
            root.updatedAt = new Date();
            root.ready = true;
        } catch (error) {
            console.warn("WeatherService: could not parse weather response:", error);
        }
    }

    onLocationChanged: {
        if (root.location.trim().length > 0)
            root.refresh();
    }

    Component.onCompleted: root.refresh()

    Process {
        id: weatherQuery

        stdout: StdioCollector {
            onStreamFinished: {
                if (text.trim().length === 0)
                    console.warn("WeatherService: provider returned an empty response");
                else
                    root.acceptWeather(text);
            }
        }
        stderr: StdioCollector {
            onStreamFinished: {
                if (text.trim().length > 0)
                    console.warn("WeatherService:", text.trim());
            }
        }
        onExited: (exitCode, exitStatus) => {
            root.loading = false;
            if (exitCode !== 0)
                console.warn("WeatherService: provider request failed with exit code", exitCode);
            if (root.refreshPending)
                Qt.callLater(() => root.refresh());
        }
    }

    Timer {
        interval: 1800000
        running: true
        repeat: true
        onTriggered: root.refresh()
    }
}
