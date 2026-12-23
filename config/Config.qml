pragma Singleton
pragma ComponentBehavior: Bound
import QtQuick
import Quickshell
import Quickshell.Io
import "layers.js" as Layers

// User settings. data/settings.json is the one source of every setting: its type, default, label
// and help (docs/config.md). Values come in layers: those defaults, then defaults.json, then
// config.json, then fixed.json; the files reload live. Derived values (wallpaper colours, launch counts) go to
// the state file instead, see Store.qml.
Singleton {
    id: root
    // The command, which also has every helper: [Config.ctl, "run", NAME, ...].
    readonly property string ctl: Qt.resolvedUrl("../bin/latticectl").toString().replace("file://", "")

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
    property bool showBusy
    property string weatherLocation
    property string weatherUnits
    property bool lyrics
    property var workRepos
    property string notesFile
    property string sideWallpaper
    property string wallpaperCrossing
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
    property string lockBackdrop
    property string lockPrompt
    property var lockParts
    property real lockDim
    property real lockBlur
    property int captureCard
    property int captureKeys
    property string captureCorner
    property string captureEditor
    property real captureDim
    property real pinSize
    property string screenshotFolder
    property string recordingFolder
    property int gifRate
    property int gifWidth
    property int rowHeight
    property real panelScale
    property int focusWidth
    property real motionSpeed
    property real colourTint
    property real groundLight
    property string colourRed
    property string colourYellow
    property string colourGreen
    property real pickerSize
    property int pickerSlant
    property real pickerReach
    property bool pickerStraight
    property int pickerGap
    property int barSize
    property int barGap
    property int windowGap
    property real barTitle
    property real levelTime
    property real trackTime
    property real toastTime
    property real hideDelay
    property int batteryLow
    property int diskNote
    property int diskFull
    property int heatNote
    property int heatHigh
    property int busyLoad
    property int dockSize
    property int weatherEvery
    property int launcherRows
    property int launcherHeight
    property real launcherGlass
    property bool launcherStraight
    property int launcherGap
    property int sessionHold
    property real sessionDim
    property var widgets
    property string loadLayer
    property string loadSource
    property real loadHeight
    property real loadBase
    property real loadOpacity
    property real loadStroke
    property int widgetGrid
    property real widgetOpacity
    property bool deepClock
    property real clockSize
    property real clockCover
    property int clockWeight
    property real clockSpacing
    property string fontClock
    property bool clockAccent
    property real clockOpacity
    property real clockShadow
    property var clockPlaces
    property real accentLift
    property real accentStrength
    property int radiusPanel
    property bool iconDuotone
    property real iconColour
    property string keyLabels
    property real textScale
    property string fontSans
    property string fontMono
    property int fontWordsWeight
    property real fontWordsRound
    property int fontWordsSlant
    property real fontWordsMono
    property int fontTitleWeight
    property real fontTitleRound
    property int fontTitleSlant
    property real fontTitleMono
    property int fontTypedWeight
    property real fontTypedRound
    property int fontTypedSlant
    property real fontTypedMono
    property int fontKeyWeight
    property real fontKeyRound
    property int fontKeySlant
    property real fontKeyMono
    property int fontCodeWeight
    property real fontCodeRound
    property int fontCodeSlant
    property real fontCodeMono
    property real fontClockRound
    property int fontClockSlant
    property real fontClockMono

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
    // fixed.json: settings that nothing in the shell can change (home-manager, mutableSettings = false).
    property var fixedData: ({})
    readonly property var fixed: Layers.fixedKeys(schema, fixedData)
    readonly property var base: Layers.layer(schema, home, defaultsData)

    // config.json has a typo or could not be read: keep it as it is.
    property bool broken: false
    // Set while applying the files, so loading does not write config.json back.
    property bool applying: false

    function apply() {
        applying = true;
        const values = Layers.layer(schema, home, defaultsData, userData, fixedData);
        for (const key of keys)
            root[key] = values[key];
        applying = false;
    }
    function save() {
        if (broken) {
            console.warn("lattice: config.json could not be read, not saving over it");
            return;
        }
        const values = {};
        for (const key of keys)
            values[key] = root[key];
        userData = Layers.changes(schema, values, base, fixed, userData);
        store.setText(JSON.stringify(userData, null, 2) + "\n");
    }
    property Timer saveTimer: Timer {
        interval: 300
        onTriggered: root.save()
    }
    function changed(key) {
        if (applying)
            return;
        if (fixed.includes(key)) {
            console.warn("lattice:", key, "is set in fixed.json (Nix) and can not be changed here");
            applying = true;
            root[key] = Layers.layer(schema, home, fixedData)[key];
            applying = false;
        } else if (ready)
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
            root[key + "Changed"].connect(() => changed(key));
    }

    property FileView schemaFile: FileView {
        path: Qt.resolvedUrl("../data/settings.json").toString().replace("file://", "")
        blockLoading: true
    }
    // A new layer value: applied only when it differs, so a reload does not undo an unsaved change.
    function take(name, data) {
        if (!data || JSON.stringify(data) === JSON.stringify(root[name]))
            return;
        root[name] = data;
        apply();
    }
    property FileView defaultsFile: FileView {
        path: root.dir + "/defaults.json"
        watchChanges: true
        printErrors: false
        onFileChanged: reload()
        onLoaded: root.take("defaultsData", root.parse(this, "defaults.json"))
        onLoadFailed: root.take("defaultsData", {})
    }
    property FileView fixedFile: FileView {
        path: root.dir + "/fixed.json"
        watchChanges: true
        printErrors: false
        onFileChanged: reload()
        onLoaded: root.take("fixedData", root.parse(this, "fixed.json"))
        onLoadFailed: root.take("fixedData", {})
    }
    // home-manager swaps links: a file watch follows the old link's target and sees nothing.
    property FileView folder: FileView {
        path: root.dir
        preload: false
        watchChanges: true
        printErrors: false
        onFileChanged: {
            root.defaultsFile.reload();
            root.fixedFile.reload();
        }
    }
    property FileView store: FileView {
        path: root.dir + "/config.json"
        watchChanges: true
        printErrors: false
        onFileChanged: reload()
        onLoaded: {
            const data = root.parse(this, "config.json");
            root.broken = !data;
            root.userData = data ?? root.userData;
            root.apply();
            root.ready = true;
        }
        // Only a file that was never there is a first run. After any other failed read the file may
        // hold settings we have not seen, so nothing is saved until a read works.
        onLoadFailed: error => {
            if (error === FileViewError.FileNotFound) {
                if (!root.ready)
                    root.importLegacy();
                return;
            }
            console.warn("lattice: could not read config.json, not saving:", FileViewError.toString(error));
            root.broken = true;
            root.ready = true;
        }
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
