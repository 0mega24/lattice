pragma Singleton
import QtQuick
import Quickshell
import Quickshell.Io
import qs.config
import "geo.js" as Geo

// Current weather, the next 24 hours and the next days from open-meteo (no key). Off until
// Config.weatherLocation names a place; the place is geocoded once per change.
Singleton {
    id: root
    readonly property bool enabled: Config.weatherLocation !== ""
    property real latitude: NaN
    property real longitude: NaN
    property string place: ""
    property real temperature: NaN
    property int code: -1
    property real feels: NaN
    property real wind: NaN
    // From this hour on: {at: hour of the day, temperature, icon}
    property var hours: []
    // From today on: {day: a Date, low, high, icon, rise, set}, the last two as [hour, minute]
    property var days: []
    property string error: ""
    // Which of the ways to ask for the place is next.
    property int tried: 0
    readonly property var asks: Geo.queries(Config.weatherLocation)
    readonly property bool ready: !isNaN(temperature)
    readonly property string unit: Config.weatherUnits === "fahrenheit" ? "°F" : "°C"
    readonly property string windUnit: Config.weatherUnits === "fahrenheit" ? "mph" : "km/h"
    function hour(at) {
        return Config.use24Hour ? String(at).padStart(2, "0") : (at % 12 || 12) + (at < 12 ? " am" : " pm");
    }
    function degrees(t) {
        return String(Math.round(t)).replace("-", "−") + "°";
    }

    // WMO weather codes to a Nerd Font glyph and a word.
    readonly property var kinds: [[[0], "󰖙", "clear"], [[1, 2], "󰖕", "partly"], [[3], "󰖐", "overcast"], [[45, 48], "󰖑", "fog"], [[51, 53, 55, 56, 57], "󰖗", "drizzle"], [[61, 63, 65, 66, 67, 80, 81, 82], "󰖖", "rain"], [[71, 73, 75, 77, 85, 86], "󰖘", "snow"], [[95, 96, 99], "󰖓", "storm"]]
    function kindOf(code) {
        return kinds.find(k => k[0].includes(code)) ?? [[], "󰖐", ""];
    }
    readonly property var kind: kindOf(code)
    readonly property string glyph: kind[1]
    readonly property string summary: kind[2] ? Tr.t("weather." + kind[2]) : ""
    // The same as a name in components/icons.js.
    readonly property string icon: iconOf(kind[2], true)
    function iconOf(word, light) {
        return !light && ["clear", "partly"].includes(word) ? "moon" : ({
                "clear": "sun",
                "partly": "cloud-sun",
                "fog": "cloud-fog",
                "drizzle": "cloud-rain",
                "rain": "cloud-rain",
                "snow": "cloud-snow",
                "storm": "cloud-lightning"
            })[word] ?? "cloud";
    }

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
            root.tried = 0;
            root.refresh();
        }
        function onWeatherUnitsChanged() {
            root.refresh();
        }
    }
    function refresh() {
        if (!enabled)
            return;
        // It asks again once the one that runs is done.
        if (fetch.running) {
            fetch.again = true;
            return;
        }
        error = "";
        if (isNaN(latitude)) {
            fetch.mode = "geo";
            fetch.command = ["curl", "-fsS", "--max-time", "10", "--get", "--data-urlencode", "name=" + (asks[tried] ?? ""), "--data", "count=50", "https://geocoding-api.open-meteo.com/v1/search"];
        } else {
            fetch.mode = "forecast";
            fetch.command = ["curl", "-fsS", "--max-time", "10", "--get", "--data", `latitude=${latitude}&longitude=${longitude}&current=temperature_2m,weather_code,apparent_temperature,wind_speed_10m&hourly=temperature_2m,weather_code,is_day&forecast_hours=24&daily=weather_code,temperature_2m_max,temperature_2m_min,sunrise,sunset&forecast_days=6&temperature_unit=${Config.weatherUnits}&wind_speed_unit=${Config.weatherUnits === "fahrenheit" ? "mph" : "kmh"}&timezone=auto`, "https://api.open-meteo.com/v1/forecast"];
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
        property bool again: false
        stdout: StdioCollector {
            onStreamFinished: {
                try {
                    const data = JSON.parse(text);
                    if (fetch.mode === "geo") {
                        const hit = Geo.pick(data.results, Config.weatherLocation, root.asks[root.tried]);
                        if (!hit && ++root.tried < root.asks.length) {
                            fetch.again = true;
                            return;
                        }
                        root.tried = 0;
                        if (!hit) {
                            root.error = Tr.t("weather.unknown", {
                                name: Config.weatherLocation
                            });
                            return;
                        }
                        root.latitude = hit.latitude;
                        root.longitude = hit.longitude;
                        root.place = hit.name;
                        fetch.again = true;
                    } else {
                        root.temperature = data.current.temperature_2m;
                        root.code = data.current.weather_code;
                        root.feels = data.current.apparent_temperature;
                        root.wind = data.current.wind_speed_10m;
                        const h = data.hourly, d = data.daily;
                        // The times are those of the place: "2026-12-23T20:00".
                        const clock = t => [Number(t.slice(11, 13)), Number(t.slice(14, 16))];
                        root.hours = h.time.map((t, i) => ({
                                    at: clock(t)[0],
                                    temperature: h.temperature_2m[i],
                                    icon: root.iconOf(root.kindOf(h.weather_code[i])[2], h.is_day[i] === 1)
                                }));
                        root.days = d.time.map((t, i) => ({
                                    day: new Date(Number(t.slice(0, 4)), Number(t.slice(5, 7)) - 1, Number(t.slice(8, 10))),
                                    low: d.temperature_2m_min[i],
                                    high: d.temperature_2m_max[i],
                                    icon: root.iconOf(root.kindOf(d.weather_code[i])[2], true),
                                    rise: clock(d.sunrise[i]),
                                    set: clock(d.sunset[i])
                                }));
                    }
                } catch (e) {
                    root.error = Tr.t("weather.failed");
                }
            }
        }
        onExited: code => {
            if (code !== 0)
                root.error = Tr.t("weather.failed");
            else if (again) {
                again = false;
                Qt.callLater(root.refresh);
            }
        }
    }
}
