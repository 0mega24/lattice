pragma Singleton
import QtQuick
import Quickshell
import Quickshell.Io
import "layers.js" as Layers

// Colours and preferences for the separate lock process. The main shell
// writes the resolved wallpaper palette to its state file; this reads it as
// data, with fixed fallbacks when the shell never ran.
QtObject {
    id: root
    readonly property string home: Quickshell.env("HOME")
    // The settings in the layers of config/Config.qml; the lock runs on its own, so it reads them itself.
    readonly property var settings: Layers.layer(schema, home, defaultsFile.values, userFile.values, fixedFile.values)
    property var schema: []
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
    readonly property string font: settings.fontSans || "0xProto Nerd Font Propo"
    readonly property string monoFont: settings.fontMono || "0xProto Nerd Font Mono"
    readonly property string clockFont: settings.fontClock || font
    readonly property bool use24Hour: settings.use24Hour !== false
    readonly property string wallpaper: settings.wallpaper || ""
    readonly property string suspendCommand: settings.suspendCommand || "loginctl suspend"
    // The sharp wallpaper instead of the blurred session.
    readonly property bool picture: settings.lockBackdrop === "wallpaper" && wallpaper !== ""
    readonly property var parts: settings.lockParts || []
    // What the shell knows about the desktop: the clock's place, the weather, waiting notifications.
    readonly property var desktop: state.desktop || ({})
    readonly property string configHome: Quickshell.env("XDG_CONFIG_HOME") || home + "/.config"
    readonly property string stateHome: Quickshell.env("XDG_STATE_HOME") || home + "/.local/state"

    readonly property int fast: settings.reduceMotion ? 0 : 150 / (settings.motionSpeed || 1)
    readonly property int slow: settings.reduceMotion ? 0 : 320 / (settings.motionSpeed || 1)

    function alpha(c, a) {
        return Qt.rgba(c.r, c.g, c.b, a);
    }
    function parse(file, fallback) {
        try {
            return JSON.parse(file.text());
        } catch (e) {
            console.warn("lock:", file.path, "unreadable:", e);
            return fallback;
        }
    }
    property FileView schemaFile: FileView {
        path: Quickshell.shellDir + "/../data/settings.json"
        blockLoading: true
        onLoaded: root.schema = root.parse(this, [])
    }
    // Plain paths: a URL outside the lock's config root resolves to qs-blackhole.
    component Layer: FileView {
        required property string name
        property var values: ({})
        path: root.configHome + "/lattice/" + name
        printErrors: false
        blockLoading: true
        onLoaded: values = root.parse(this, {})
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
        blockLoading: true
        watchChanges: true
        onFileChanged: reload()
        // A half-written file keeps what was there.
        onLoaded: root.state = root.parse(this, root.state)
    }
}
