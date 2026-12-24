pragma Singleton
import QtQuick
import Quickshell
import Quickshell.Io
import "../config/layers.js" as Layers
import "../config/toml.js" as Toml
import "../config/fonts.js" as Fonts

// Colours and preferences for the separate lock process. The main shell
// writes the resolved wallpaper palette to its state file; this reads it as
// data, with fixed fallbacks when the shell never ran.
QtObject {
    id: root
    readonly property string home: Quickshell.env("HOME")
    // The settings in the layers of config/Config.qml; the lock runs on its own, so it reads them itself.
    readonly property var settings: Layers.layer(schema, home, ...[defaultsFile, userFile, fixedFile].map(f => Toml.settings(schema, f.values)))
    property var schema: []
    property var state: ({})
    readonly property bool light: settings.mode === "light"
    readonly property var palette: state.palette || ({})
    readonly property color background: palette.background || (light ? "#f0edf5" : "#141618")
    readonly property color foreground: palette.foreground || (light ? "#30283b" : "#eaebec")
    readonly property color muted: palette.muted || (light ? "#756a82" : "#aeb4b7")
    readonly property color accent: palette.accent || (light ? "#446d8e" : "#9ebad1")
    // A key on glass, and the tile of what is chosen (Colors.glassBright, Colors.glassChosen).
    readonly property color bright: palette.bright || accent
    readonly property color chosen: palette.chosen || mix(surface, accent, 0.35)
    readonly property color border: palette.border || (light ? "#d1c8df" : "#393f42")
    readonly property color surface: palette.surface || (light ? "#ffffff" : "#1d2122")
    // The glass of the shell (theme/Colors.qml).
    readonly property color glass: alpha(surface, light ? (1 + (settings.launcherGlass ?? 0.4)) / 2 : settings.launcherGlass ?? 0.4)
    readonly property color red: palette.red || (light ? "#a52c50" : "#ffa0b6")
    readonly property var faces: Fonts.faces(settings)
    property Instantiator bundled: Instantiator {
        model: Fonts.files
        FontLoader {
            required property string modelData
            source: "file://" + Quickshell.shellDir + "/fonts/" + modelData
        }
    }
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

    // A time in milliseconds by the motion settings.
    function time(ms) {
        return settings.reduceMotion ? 0 : ms / (settings.motionSpeed || 1);
    }
    readonly property int fast: time(150)
    readonly property int slow: time(320)

    function alpha(c, a) {
        return Qt.rgba(c.r, c.g, c.b, a);
    }
    function mix(a, b, t) {
        return Qt.rgba(a.r + (b.r - a.r) * t, a.g + (b.g - a.g) * t, a.b + (b.b - a.b) * t, a.a + (b.a - a.a) * t);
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
        path: Quickshell.shellDir + "/data/settings.json"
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
        onLoaded: {
            try {
                values = Toml.read(text()).data;
            } catch (e) {
                console.warn("lock:", name, e.message);
            }
        }
    }
    property Layer defaultsFile: Layer {
        name: "defaults.toml"
    }
    property Layer userFile: Layer {
        name: "config.toml"
    }
    property Layer fixedFile: Layer {
        name: "fixed.toml"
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
