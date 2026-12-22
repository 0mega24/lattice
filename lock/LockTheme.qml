pragma Singleton
import QtQuick
import Quickshell
import Quickshell.Io

// Colours and preferences for the separate lock process. The main shell
// writes the resolved wallpaper palette to its state file; this reads it as
// data, with fixed fallbacks when the shell never ran.
QtObject {
    id: root
    // The files of config/Config.qml, in its order; the lock runs on its own, so it reads them itself.
    readonly property var settings: Object.assign({}, defaultsFile.values, userFile.values, fixedFile.values)
    property var state: ({})
    readonly property bool light: settings.mode === "light"
    readonly property var palette: state.palette || ({})
    readonly property color background: palette.background || (light ? "#f0edf5" : "#141618")
    readonly property color foreground: palette.foreground || (light ? "#30283b" : "#eaebec")
    readonly property color muted: palette.muted || (light ? "#756a82" : "#aeb4b7")
    readonly property color accent: palette.accent || (light ? "#446d8e" : "#9ebad1")
    readonly property color border: palette.border || (light ? "#d1c8df" : "#393f42")
    readonly property color surface: palette.surface || (light ? "#ffffff" : "#1d2122")
    readonly property color textOnAccent: palette.onAccent || (light ? "#ffffff" : "#132839")
    readonly property color red: palette.red || (light ? "#a52c50" : "#ffa0b6")
    readonly property string font: "0xProto Nerd Font Propo"
    readonly property string monoFont: "0xProto Nerd Font Mono"
    readonly property bool use24Hour: settings.use24Hour !== false
    readonly property string wallpaper: (settings.wallpaper || "").replace(/^~\//, Quickshell.env("HOME") + "/")
    readonly property string suspendCommand: settings.suspendCommand || "loginctl suspend"
    readonly property string configHome: Quickshell.env("XDG_CONFIG_HOME") || Quickshell.env("HOME") + "/.config"
    readonly property string stateHome: Quickshell.env("XDG_STATE_HOME") || Quickshell.env("HOME") + "/.local/state"
    // Plain paths: a URL outside the lock's config root resolves to qs-blackhole.
    component Layer: FileView {
        required property string name
        property var values: ({})
        path: root.configHome + "/lattice/" + name
        printErrors: false
        onLoaded: {
            try {
                values = JSON.parse(text());
            } catch (e) {
                console.warn("lock:", name, "unreadable:", e);
            }
        }
    }
    property Layer defaultsFile: Layer {
        name: "defaults.json"
    }
    property Layer userFile: Layer {
        name: "config.json"
    }
    property Layer fixedFile: Layer {
        name: "fixed.json"
    }
    property FileView stateFile: FileView {
        path: root.stateHome + "/lattice/state.json"
        printErrors: false
        onLoaded: {
            try {
                root.state = JSON.parse(text());
            } catch (e) {
                console.warn("lock: state.json unreadable:", e);
            }
        }
    }
}
