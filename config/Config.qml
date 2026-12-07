pragma Singleton
pragma ComponentBehavior: Bound
import QtQuick
import Quickshell
import Quickshell.Io

// User settings. ~/.config/lattice/config.json holds what a person would write
// by hand and reloads live when edited. Derived values (wallpaper colours,
// launch counts) go to the state file instead, see Store.qml.
Singleton {
    id: root

    property string mode: "dark" // dark | light; colours always come from the wallpaper
    property string wallpaper: ""
    property string wallpaperDirectory: Quickshell.env("HOME") + "/Pictures"
    // Outline when the new wallpaper has a clear subject (its map is built
    // in the background by scripts/wallmap), colonies otherwise.
    property var wallpaperTransition: ({
            shader: "outline",
            duration: 2000,
            fallback: "colonies",
            fallbackDuration: 1800
        })
    property var wallpaperTransitions: ({})
    // Where each wallpaper sits on screen, by file name: { x, y, zoom } (see components/frame.js).
    property var wallpaperFrames: ({})
    property string terminal: Quickshell.env("HOME") + "/.config/shale/terminal.sh"
    property bool use24Hour: true
    property bool doNotDisturb: false
    property bool idleLock: true
    property int lockTimeout: 300
    property string suspendCommand: "loginctl suspend"
    property real panelOpacity: 0.82
    // Fill of the floating bar groups and the island; 0 leaves only the blur.
    property real barOpacity: 0.82
    // "float": separate groups; "band": one full-width bar; "auto": band while
    // the desktop uses Shale's gapless monocle layout, float otherwise.
    property string barStyle: "auto"
    // CPU and memory readout in the bar (the "stats" module).
    property bool showStats: false
    // A place name for open-meteo (for example "Berlin"); empty turns weather off.
    property string weatherLocation: ""
    property string weatherUnits: "celsius" // or "fahrenheit"
    // The current lyric line in the island; sends the playing track's name to lrclib.net.
    property bool lyrics: false
    // Dashboard work tab: repos whose bd ready list it shows, and the notes file.
    property var workRepos: []
    property string notesFile: "~/notes/lattice.md"
    // Clock, media and weather on the wallpaper: "always", "desktop" (only while no
    // window covers the screen) or "off".
    property string desktopWidgets: "always"
    // Auto-hiding dock on the bottom edge; off by default.
    property bool dock: false
    property int dockApps: 8
    property bool reduceMotion: false
    property bool nightLight: false
    property int nightLightTemp: 3800
    // Bar modules per group, in order. Unknown names are skipped.
    property var bar: ({
            left: ["mark", "workspaces", "window"],
            center: ["island"],
            right: ["privacy", "stats", "recording", "tray", "authix", "status", "notifications", "power"]
        })

    property bool ready: false

    readonly property var keys: ["mode", "wallpaper", "wallpaperDirectory", "wallpaperTransition", "wallpaperTransitions", "wallpaperFrames", "terminal", "use24Hour", "doNotDisturb", "idleLock", "lockTimeout", "suspendCommand", "panelOpacity", "barOpacity", "barStyle", "showStats", "weatherLocation", "weatherUnits", "lyrics", "workRepos", "notesFile", "desktopWidgets", "dock", "dockApps", "reduceMotion", "nightLight", "nightLightTemp", "bar"]
    readonly property string dir: (Quickshell.env("XDG_CONFIG_HOME") || Quickshell.env("HOME") + "/.config") + "/lattice"
    // The old shell's settings, read once when Lattice has no config yet.
    readonly property string legacyPath: (Quickshell.env("XDG_CONFIG_HOME") || Quickshell.env("HOME") + "/.config") + "/quickshell/settings.json"

    // Set while applying the file, so loading does not write the file back.
    property bool applying: false

    function apply(data) {
        applying = true;
        for (const key of keys)
            if (data[key] !== undefined && data[key] !== null && typeof data[key] === typeof root[key])
                root[key] = data[key];
        applying = false;
    }
    function save() {
        const data = {};
        for (const key of keys)
            data[key] = root[key];
        store.setText(JSON.stringify(data, null, 2) + "\n");
    }
    property Timer saveTimer: Timer {
        interval: 300
        onTriggered: root.save()
    }
    function queueSave() {
        if (ready && !applying)
            saveTimer.restart();
    }
    Component.onCompleted: {
        for (const key of keys)
            root[key + "Changed"].connect(queueSave);
    }

    property FileView store: FileView {
        path: root.dir + "/config.json"
        watchChanges: true
        printErrors: false
        onFileChanged: reload()
        onLoaded: {
            try {
                root.apply(JSON.parse(text()));
            } catch (e) {
                console.warn("lattice: config.json is not valid JSON, keeping current settings:", e);
            }
            root.ready = true;
        }
        onLoadFailed: root.importLegacy()
        onSaveFailed: console.warn("lattice: could not write", path)
    }
    // First run: take over the old shell's choices, then write our own file.
    property FileView legacy: FileView {
        path: root.legacyPath
        blockLoading: true
        printErrors: false
    }
    function importLegacy() {
        try {
            const old = JSON.parse(legacy.text());
            apply({
                mode: old.theme === "dynamic-light" || old.theme === "dawn" ? "light" : "dark",
                wallpaper: old.wallpaper,
                wallpaperDirectory: old.wallpaperDirectory,
                wallpaperTransition: old.wallpaperTransition,
                wallpaperTransitions: old.wallpaperTransitions,
                terminal: old.terminal,
                use24Hour: old.use24Hour,
                doNotDisturb: old.doNotDisturb,
                idleLock: old.idleLock,
                lockTimeout: old.lockTimeout,
                suspendCommand: old.suspendCommand,
                panelOpacity: old.panelOpacity,
                nightLight: old.nightLight,
                nightLightTemp: old.nightLightTemp
            });
        } catch (e) {
            console.warn("lattice: no old settings to import, using defaults:", e);
        }
        ready = true;
        makeDir.running = true;
    }
    // The folder must exist before the first save.
    property Process makeDir: Process {
        command: ["mkdir", "-p", root.dir]
        onExited: root.save()
    }
}
