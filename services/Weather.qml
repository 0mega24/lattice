pragma Singleton
import QtQuick
import Quickshell
import Quickshell.Io
import qs.config

// Current weather and the next hours from open-meteo (no key). Off until
// Config.weatherLocation names a place; the place is geocoded once per change.
Singleton {
    id: root
    readonly property bool enabled: Config.weatherLocation !== ""
    property real latitude: NaN
    property real longitude: NaN
    property string place: ""
    property real temperature: NaN
    property int code: -1
    property var next: [] // temperatures of the next 6 hours
    property string error: ""
    readonly property bool ready: !isNaN(temperature)
    readonly property string unit: Config.weatherUnits === "fahrenheit" ? "°F" : "°C"

    // WMO weather codes to a Nerd Font glyph and a word.
    readonly property var kinds: [[[0], "󰖙", "clear"], [[1, 2], "󰖕", "partly cloudy"], [[3], "󰖐", "overcast"], [[45, 48], "󰖑", "fog"], [[51, 53, 55, 56, 57], "󰖗", "drizzle"], [[61, 63, 65, 66, 67, 80, 81, 82], "󰖖", "rain"], [[71, 73, 75, 77, 85, 86], "󰖘", "snow"], [[95, 96, 99], "󰖓", "storm"]]
    readonly property var kind: kinds.find(k => k[0].includes(code)) ?? [[], "󰖐", ""]
    readonly property string glyph: kind[1]
    readonly property string summary: kind[2]
    // The same as a name in components/icons.js.
    readonly property string icon: ({
            "clear": "sun",
            "partly cloudy": "cloud-sun",
            "fog": "cloud-fog",
            "drizzle": "cloud-rain",
            "rain": "cloud-rain",
            "snow": "cloud-snow",
            "storm": "cloud-lightning"
        })[summary] ?? "cloud"

    onEnabledChanged: refresh()
    // After sleep, or offline before: the network needs a moment to come up.
    Connections {
        target: Network
        function onPrimaryChanged() {
            if (Network.primary)
                root.refresh();
        }
    }
    Connections {
        target: Config
        function onWeatherLocationChanged() {
            root.latitude = NaN;
            root.refresh();
        }
        function onWeatherUnitsChanged() {
            root.refresh();
        }
    }
    function refresh() {
        if (!enabled || fetch.running)
            return;
        error = "";
        if (isNaN(latitude)) {
            fetch.mode = "geo";
            fetch.command = ["curl", "-fsS", "--max-time", "10", "--get", "--data-urlencode", "name=" + Config.weatherLocation, "--data", "count=1", "https://geocoding-api.open-meteo.com/v1/search"];
        } else {
            fetch.mode = "forecast";
            fetch.command = ["curl", "-fsS", "--max-time", "10", "--get", "--data", `latitude=${latitude}&longitude=${longitude}&current=temperature_2m,weather_code&hourly=temperature_2m&forecast_hours=7&temperature_unit=${Config.weatherUnits}&timezone=auto`, "https://api.open-meteo.com/v1/forecast"];
        }
        fetch.running = true;
    }
    Timer {
        interval: Config.weatherEvery * 60 * 1000
        running: root.enabled
        repeat: true
        triggeredOnStart: true
        onTriggered: root.refresh()
    }
    Process {
        id: fetch
        property string mode: ""
        stdout: StdioCollector {
            onStreamFinished: {
                try {
                    const data = JSON.parse(text);
                    if (fetch.mode === "geo") {
                        const hit = data.results?.[0];
                        if (!hit) {
                            root.error = "no place named " + Config.weatherLocation;
                            return;
                        }
                        root.latitude = hit.latitude;
                        root.longitude = hit.longitude;
                        root.place = hit.name;
                        Qt.callLater(root.refresh);
                    } else {
                        root.temperature = data.current.temperature_2m;
                        root.code = data.current.weather_code;
                        root.next = data.hourly.temperature_2m.slice(1, 7);
                    }
                } catch (e) {
                    root.error = "weather unavailable";
                }
            }
        }
        onExited: code => {
            if (code !== 0)
                root.error = "weather unavailable";
        }
    }
}
