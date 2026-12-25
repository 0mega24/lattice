pragma Singleton
import QtQuick
import Quickshell

// What is open where. Runtime only; nothing here is saved.
Singleton {
    id: root

    // controls (the ribbon, see `sections`), launcher, polkit, dashboard, settings, desktop, wallpapers, widgets
    property string panel: ""
    property var screen: null
    property var focusedScreen: null
    // The control that opened the panel, in screen coordinates. The panel
    // grows out of this rectangle and shrinks back into it.
    property rect origin: Qt.rect(0, 0, 0, 0)
    property string launcherQuery: ""
    // What the launcher picks apps for instead of starting them: "desktop" (shortcuts), "dock" or nothing; and the panel it goes back to.
    property string launcherFor: ""
    property string launcherFrom: ""
    onPanelChanged: if (panel !== "launcher")
        launcherFor = ""
    function pick(goal) {
        launcherFrom = panel === "settings" ? panel : "";
        launcherQuery = "";
        launcherFor = goal;
        panel = "launcher";
    }
    property var polkit: null
    // Off at the start: on, the session never locks by itself (IdleMonitor in shell.qml).
    // Stays over a reload of the shell, not over a new start.
    property alias caffeine: kept.caffeine
    PersistentProperties {
        id: kept
        reloadableId: "kept"
        property bool caffeine: false
    }

    // Island: a level shown for a moment after a volume or brightness key.
    property string level: "" // volume, brightness, mic
    property real levelValue: 0
    property int levelSerial: 0
    // Island: one small change that just happened: {icon, name, about, tone}; tone is the color of the icon, or empty.
    property var news: null
    property int trackPeekSerial: 0
    property int islandSerial: 0 // `latticectl island`
    // The piece of the dashboard that is open, by its name in Config.dashboardTabs.
    property string dash: "today"
    // Search text the authenticator starts with (IPC `authix search`).
    property string authixQuery: ""
    // The launcher has the list of the windows.
    property bool listsWindows: false
    // The tray item whose menu the tray panel shows.
    property var trayItem: null
    // The app of the dock whose menu shows: {entry, toplevel}; null is the dock itself.
    property var dockItem: null
    // The shortcut of the desktop whose menu shows: what it opens.
    property string shortcut: ""
    property int settingsTab: 0
    // Settings open with the cursor in the words to find.
    property bool settingsFind: false
    // The keys are a section of the settings.
    function keysToo(name) {
        if (name !== "keys")
            return name;
        settingsTab = 4;
        settingsFind = true;
        return "settings";
    }
    // The action of the window labels while they show (WindowLabels).
    property string labels: ""
    // Full-screen workspace and window overview.
    property bool overview: false
    readonly property bool wallpapers: panel === "wallpapers"
    // The panel that handed off to the wallpaper picker; closing the picker reopens it.
    property string wallpapersFrom: ""
    // Capture: "region", "window", "screen", "record", or "full" (instant).
    property string shotMode: "region"
    property int shotSerial: 0
    function screenshot(mode) {
        shotMode = mode || "region";
        shotSerial++;
    }

    // The ribbon at the right (panel "controls"): which piece of it is open. The first names are those that keys and scripts ask for.
    readonly property var sections: ({
            wifi: "network",
            network: "network",
            switches: "switches",
            battery: "battery",
            bluetooth: "bluetooth",
            audio: "levels",
            notifications: "notifications",
            session: "power",
            tray: "tray",
            authix: "authix"
        })
    // Whether that panel, or that piece of the ribbon, is what is open.
    function shows(name) {
        return panel === (sections[name] ? "controls" : name) && (!sections[name] || section === sections[name]);
    }
    // Whether that piece of the ribbon shows, open or folded: what changes there needs no word elsewhere.
    function tells(piece) {
        return panel === "controls" && (!alone || section === piece) || piece === "switches" && panel === "settings";
    }
    // Whether the bar of the main display has that module.
    function inBar(name) {
        return [].concat(Config.bar.left ?? [], Config.bar.center ?? [], Config.bar.right ?? []).includes(name);
    }
    property string section: "levels"
    // The pieces of it that were folded by hand.
    property var folded: []
    // Only that piece shows, below its slice of the bar; the others are a press on its head away.
    property bool alone: false
    // Alt is down while a panel has the keyboard: key labels show then (Config.keyLabels "alt").
    property bool altHeld: false

    // Screens compare by output name: after a restart the same monitor can be a new object.
    function sameScreen(a, b) {
        return !!a && !!b && a.name === b.name;
    }
    function screenOr(s) {
        return s || focusedScreen || screen || Quickshell.screens[0];
    }
    function open(name, s, rect) {
        const target = screenOr(s);
        // From another section to the keys, not closed.
        const turns = name === "keys" && panel === "settings" && settingsTab !== 4 && sameScreen(screen, target);
        name = keysToo(name);
        if (turns)
            return;
        const part = sections[name];
        if (part) {
            name = "controls";
            const lone = panel === name ? alone : Config.controlsAlone;
            const other = section !== part;
            section = part;
            // It is open at another piece: that one opens in its place.
            if (panel === name && other && sameScreen(screen, target))
                return;
            alone = lone;
        } else if (panel !== "controls")
            alone = false;
        // The launcher has one place, so asking again closes it from every screen.
        if (panel === name && (name === "launcher" || sameScreen(screen, target))) {
            close();
            return;
        }
        screen = target;
        origin = rect || Qt.rect(0, 0, 0, 0);
        if (name === "launcher")
            launcherQuery = "";
        wallpapersFrom = "";
        panel = name;
    }
    // Moves to a related page without closing, keeping the origin.
    function go(name) {
        name = keysToo(name);
        if (sections[name])
            section = sections[name];
        alone = !!sections[name] && Config.controlsAlone;
        panel = sections[name] ? "controls" : name;
    }
    function close() {
        const from = wallpapers ? wallpapersFrom : launcherFor ? launcherFrom : "";
        wallpapersFrom = "";
        panel = from;
    }
    // The user went elsewhere: another workspace, another window, another screen.
    function leave() {
        wallpapersFrom = "";
        panel = "";
    }
    // The display the overview is on; it stays there while the focus moves.
    property var overviewScreen: null
    function toggleOverview(s) {
        if (!overview)
            overviewScreen = screenOr(s);
        overview = !overview;
    }
    function tell(icon, name, about, tone) {
        news = {
            icon,
            name,
            about: about || "",
            tone: tone || ""
        };
    }
    function showLevel(kind, value) {
        if (tells("levels"))
            return;
        level = kind;
        levelValue = value;
        levelSerial++;
    }
}
