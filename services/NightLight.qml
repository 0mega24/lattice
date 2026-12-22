pragma Singleton
import QtQuick
import Quickshell
import Quickshell.Io
import qs.config

// Warm screen colours: runs wlsunset at a fixed temperature while on.
Singleton {
    readonly property bool available: probe.found
    Process {
        id: probe
        property bool found: false
        running: true
        command: ["sh", "-c", "command -v wlsunset"]
        onExited: code => found = code === 0
    }
    Process {
        running: Config.ready && Config.nightLight && probe.found
        // wlsunset needs high > low; one kelvin apart pins the temperature.
        command: ["wlsunset", "-T", String(Config.nightLightTemp + 1), "-t", String(Config.nightLightTemp)]
    }
}
