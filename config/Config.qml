pragma Singleton
pragma ComponentBehavior: Bound
import QtQuick
import Quickshell
import Quickshell.Io
import "layers.js" as Layers
import "toml.js" as Toml

// User settings. data/settings.json is the one source of every setting: its type, default, label
// and help (docs/config.md). Values come in layers: those defaults, then defaults.toml, then
// config.toml, then fixed.toml; the files reload live. Derived values (wallpaper colors, launch counts) go to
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
    property string language
    property bool use24Hour
    property bool doNotDisturb
    property bool idleLock
    property int lockTimeout
    property string suspendCommand
    property real barOpacity
    property string barStyle
    property var barHide
    property real barSolid
    property int islandClock
    property bool islandGlass
    property var islandSide
    property string islandArt
    property var islandNews
    property real newsTime
    property int islandText
    property string islandDate
    property int islandCover
    property int islandHeight
    property int islandSong
    property bool showStats
    property bool showBusy
    property string weatherLocation
    property string weatherUnits
    property bool lyrics
    property var workRepos
    property string calendarFeeds
    property int calendarNotice
    property int calendarEvery
    property string notesFile
    property string spotifyTheme
    property string vesktopTheme
    property string sideWallpaper
    property string wallpaperCrossing
    property string desktopWidgets
    property bool dock
    property int dockApps
    property bool reduceMotion
    property int barsRate
    property int barsRateBattery
    property bool nightLight
    property int nightLightTemp
    property var bar
    property var barScreens
    property var controls
    property var launcherModes
    property int launcherPreview
    property var dashboardTabs
    property var dashboardLoads
    property bool settingsAll
    property string songPlace
    property string widgetStyle
    property bool songCover
    property bool songBars
    property int dashboardHeight
    property real dashboardDim
    property string lockBackdrop
    property string lockPrompt
    property real lockRingSize
    property bool lockFollow
    property var lockParts
    property real lockDim
    property real lockBlur
    property int captureCard
    property int captureKeys
    property bool captureHover
    property string captureCorner
    property string captureEditor
    property real captureDim
    property string captureEnter
    property int captureWords
    property real pinSize
    property bool hidePrivateTitles
    property string screenshotFolder
    property string recordingFolder
    property int gifRate
    property int gifWidth
    property int rowHeight
    property real motionSpeed
    property real colorTint
    property real groundLight
    property string colorRed
    property string colorYellow
    property string colorGreen
    property real pickerSize
    property int pickerSlant
    property real pickerReach
    property real chosenSlant
    property int pieceGap
    property int pieceRadius
    property int pickerGap
    property bool pickerLean
    property int wallpaperGlide
    property int barSize
    property int barGap
    property int barCut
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
    property int controlsWidth
    property int barText
    property int barPad
    property var barStatus
    property bool controlsAlone
    property var barBlocks
    property bool dockFrequent
    property var dockPinned
    property real menuHeight
    property int controlsHeight
    property int controlsText
    property int controlsFold
    property int controlsLevel
    property int controlsColumn
    property real overviewSize
    property real overviewDim
    property bool overviewTitles
    property bool tabTitles
    property bool tabIcons
    property string labelKeys
    property var controlsLevels
    property real launcherGlass
    property real panelOpacity
    property real glassSolid
    property bool launcherBlur
    property string glassShows
    property real glassBlur
    property int launcherText
    property int launcherGap
    property int sessionHold
    property var widgets
    property var shortcuts
    property int shortcutSize
    property int shortcutColumns
    property string wallpaperVideo
    property string videoScreens
    property string wallpaperEffect
    property var wallpaperEffects
    property real effectAmount
    property string effectLayer
    property bool effectPointer
    property string effectScreens
    property int parallax
    property string effectFollows
    property int effectRate
    property int effectRateBattery
    property string loadLayer
    property string loadSource
    property string loadShape
    property string loadScreens
    property bool loadGlide
    property bool loadNames
    property real loadHeight
    property real loadBase
    property real loadOpacity
    property real loadStroke
    property int widgetGrid
    property string widgetDepth
    property real widgetCover
    property real widgetOpacity
    property string clockDate
    property bool deepClock
    property real clockSize
    property real clockCover
    property int clockOutline
    property int subjectFeather
    property string subjectStyle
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
    property real iconColor
    property string keyLabels
    property real textScale
    property string fontSans
    property string fontMono
    property int fontWordsWeight
    property int fontTitleWeight
    property int fontTypedWeight
    property int fontKeyWeight
    property int fontCodeWeight

    property bool ready: false

    readonly property var schema: JSON.parse(schemaFile.text())
    readonly property var keys: schema.map(s => s.key)
    readonly property string home: Quickshell.env("HOME")
    readonly property string dir: (Quickshell.env("XDG_CONFIG_HOME") || home + "/.config") + "/lattice"
    // The parsed defaults.toml and config.toml; the base is what config.toml is saved against.
    property var defaultsData: ({})
    property var userData: ({})
    // fixed.toml: settings that nothing in the shell can change (home-manager, mutableSettings = false).
    property var fixedData: ({})
    readonly property var fixed: Layers.fixedKeys(schema, fixedData)
    property var base: ({})

    // The text of config.toml, with the user's comments.
    property string written: ""
    // config.toml has a typo or could not be read: keep it as it is.
    property bool broken: false
    // Set while applying the files, so loading does not write config.toml back.
    property bool applying: false

    function apply() {
        applying = true;
        const values = Layers.layer(schema, home, defaultsData, userData, fixedData);
        for (const key of keys)
            root[key] = values[key];
        base = Layers.standard(schema, home, defaultsData, values);
        applying = false;
    }
    // What follows `key` and was not set apart goes with it.
    function lead(key) {
        const followers = schema.filter(s => s.follows === key).map(s => s.key);
        if (!followers.length)
            return;
        const old = base;
        base = Layers.standard(schema, home, defaultsData, root);
        applying = true;
        for (const f of followers)
            if (!fixed.includes(f) && root[f] === old[f])
                root[f] = base[f];
        applying = false;
    }
    function save() {
        if (broken) {
            console.warn("lattice: config.toml could not be read, not saving over it");
            return;
        }
        const values = {};
        for (const key of keys)
            values[key] = root[key];
        userData = Layers.changes(schema, values, base, fixed, userData);
        // In the user's own file: only what changed is touched.
        written = Toml.write(schema, written || Toml.opening, userData);
        store.setText(written);
    }
    property Timer saveTimer: Timer {
        interval: 300
        onTriggered: root.save()
    }
    function changed(key) {
        if (applying)
            return;
        if (fixed.includes(key)) {
            console.warn("lattice:", key, "is set in fixed.toml (Nix) and can not be changed here");
            applying = true;
            root[key] = Layers.layer(schema, home, fixedData)[key];
            applying = false;
        } else if (ready) {
            lead(key);
            saveTimer.restart();
        }
    }
    function parse(file, name) {
        try {
            const data = Toml.parse(schema, Toml.renewed(schema, file.text()));
            if (mistake.startsWith(name))
                mistake = "";
            return data;
        } catch (e) {
            mistake = `${name}, ${e.message}`;
            console.warn(`lattice: ${mistake}; keeping the current settings`);
            return null;
        }
    }
    // Said on screen too, once an editor has had the time to finish writing the file.
    property string mistake: ""
    onMistakeChanged: mistake ? tell.restart() : tell.stop()
    property Timer tell: Timer {
        interval: 1000
        onTriggered: Quickshell.execDetached(["notify-send", "-a", "Lattice", Tr.t("told.settings"), root.mistake])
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
        path: root.dir + "/defaults.toml"
        watchChanges: true
        printErrors: false
        onFileChanged: reload()
        onLoaded: root.take("defaultsData", root.parse(this, "defaults.toml"))
        onLoadFailed: root.take("defaultsData", {})
    }
    property FileView fixedFile: FileView {
        path: root.dir + "/fixed.toml"
        watchChanges: true
        printErrors: false
        onFileChanged: reload()
        onLoaded: root.take("fixedData", root.parse(this, "fixed.toml"))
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
        path: root.dir + "/config.toml"
        watchChanges: true
        printErrors: false
        onFileChanged: reload()
        onLoaded: {
            const data = root.parse(this, "config.toml");
            root.broken = !data;
            if (data)
                root.written = Toml.renewed(root.schema, text());
            root.userData = data ?? root.userData;
            root.apply();
            root.ready = true;
            // Old names become new ones in the file too: the lock and the login screen read it.
            if (data && root.written !== text())
                saveTimer.restart();
        }
        // Only a file that was never there is a first run. After any other failed read the file may
        // hold settings we have not seen, so nothing is saved until a read works.
        onLoadFailed: error => {
            if (error === FileViewError.FileNotFound) {
                if (!root.ready)
                    root.begin();
                return;
            }
            console.warn("lattice: could not read config.toml, not saving:", FileViewError.toString(error));
            root.broken = true;
            root.ready = true;
        }
        onSaveFailed: console.warn("lattice: could not write", path)
        // Taken over: nothing reads the JSON file any more.
        onSaved: if (root.imported) {
            root.imported = false;
            Quickshell.execDetached(["mv", root.dir + "/config.json", root.dir + "/config.json.old"]);
        }
    }
    // First run: take over the settings of config.json, which this file was before it was TOML.
    property bool imported: false
    property FileView json: FileView {
        path: root.dir + "/config.json"
        blockLoading: true
        printErrors: false
    }
    function begin() {
        const old = json.text();
        if (old)
            try {
                const data = JSON.parse(old);
                for (const s of schema)
                    for (const name of s.old ?? [])
                        if (name in data) {
                            data[s.key] = data[s.key] ?? data[name];
                            delete data[name];
                        }
                userData = data;
                imported = true;
                apply();
            } catch (e) {
                console.warn("lattice: config.json is not valid JSON, starting with the defaults:", e);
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
