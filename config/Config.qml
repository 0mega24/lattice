pragma Singleton
pragma ComponentBehavior: Bound
import QtQuick
import Quickshell
import Quickshell.Io
import "layers.js" as Layers

// User settings. data/settings.json is the one source of every setting: its type, default, label
// and help (docs/config.md). Values come in layers: those defaults, then defaults.json, then
// config.json; the last two reload live. Derived values (wallpaper colours, launch counts) go to
// the state file instead, see Store.qml.
Singleton {
    id: root

    // One property per setting of data/settings.json, with no default here (tests/config.mjs).
    property string mode
    property string wallpaper
    property string wallpaperDirectory
    property var wallpaperTransition
    property var wallpaperTransitions
    property var wallpaperFrames
    property string terminal
    property bool use24Hour
    property bool doNotDisturb
    property bool idleLock
    property int lockTimeout
    property string suspendCommand
    property real panelOpacity
    property real barOpacity
    property string barStyle
    property bool showStats
    property string weatherLocation
    property string weatherUnits
    property bool lyrics
    property var workRepos
    property string notesFile
    property string sideWallpaper
    property string desktopWidgets
    property bool dock
    property int dockApps
    property bool reduceMotion
    property bool nightLight
    property int nightLightTemp
    property var bar
    property var controls
    property var launcherModes
    property var dashboardTabs
    property var desktopItems
    property int radiusPanel
    property bool iconDuotone
    property real textScale
    property string fontSans
    property string fontMono

    property bool ready: false

    readonly property var schema: JSON.parse(schemaFile.text())
    readonly property var keys: schema.map(s => s.key)
    readonly property string home: Quickshell.env("HOME")
    readonly property string dir: (Quickshell.env("XDG_CONFIG_HOME") || home + "/.config") + "/lattice"
    // The old shell's settings, read once when Lattice has no config yet.
    readonly property string legacyPath: (Quickshell.env("XDG_CONFIG_HOME") || home + "/.config") + "/quickshell/settings.json"

    // The parsed defaults.json and config.json; the base is what config.json is saved against.
    property var defaultsData: ({})
    property var userData: ({})
    readonly property var base: Layers.layer(schema, home, defaultsData)

    // Set while applying the files, so loading does not write config.json back.
    property bool applying: false

    function apply() {
        applying = true;
        const values = Layers.layer(schema, home, defaultsData, userData);
        for (const key of keys)
            root[key] = values[key];
        applying = false;
    }
    function save() {
        const values = {};
        for (const key of keys)
            values[key] = root[key];
        userData = Layers.changes(schema, values, base);
        store.setText(JSON.stringify(userData, null, 2) + "\n");
    }
    property Timer saveTimer: Timer {
        interval: 300
        onTriggered: root.save()
    }
    function queueSave() {
        if (ready && !applying)
            saveTimer.restart();
    }
    function parse(file, name) {
        try {
            return JSON.parse(file.text());
        } catch (e) {
            console.warn("lattice:", name, "is not valid JSON, keeping current settings:", e);
            return null;
        }
    }
    // The schema defaults first, so nothing reads an empty setting before the files load.
    Component.onCompleted: {
        apply();
        for (const key of keys)
            root[key + "Changed"].connect(queueSave);
    }

    property FileView schemaFile: FileView {
        path: Qt.resolvedUrl("../data/settings.json").toString().replace("file://", "")
        blockLoading: true
    }
    property FileView defaultsFile: FileView {
        path: root.dir + "/defaults.json"
        watchChanges: true
        printErrors: false
        onFileChanged: reload()
        onLoaded: {
            root.defaultsData = root.parse(this, "defaults.json") ?? root.defaultsData;
            root.apply();
        }
    }
    property FileView store: FileView {
        path: root.dir + "/config.json"
        watchChanges: true
        printErrors: false
        onFileChanged: reload()
        onLoaded: {
            root.userData = root.parse(this, "config.json") ?? root.userData;
            root.apply();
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
            userData = {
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
            };
            apply();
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
