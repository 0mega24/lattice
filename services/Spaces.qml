pragma Singleton
import QtQuick
import Quickshell
import Quickshell.Io
import Quickshell.Wayland
import qs.config

// The workspaces of each display with the windows in them, for the bar and the overview. All that these two know of Shale comes from
// here: with its event stream (branch `stream`) only this file changes.
Singleton {
    id: root
    // [{id, app, title, icon, x, y, w, h, floats, focused, monitor, space}], as Shale has them. The place is on its display.
    property var windows: []
    // The last window that had the keys, for each workspace ("monitor/name").
    property var last: ({})
    // Window id -> its picture, as of the last time the overview opened.
    property var shots: ({})
    // The window with the keys as Wayland names it, and which one that was when `windows` came: until Shale has said that another
    // has the keys, its title is not the one of the window that is `focused` here.
    readonly property var toplevel: ToplevelManager.activeToplevel
    property var known: null
    onToplevelChanged: Shale.queryWindows()

    function outputOf(screenName) {
        return Shale.outputs.find(o => o.connector === screenName || o.name === screenName) ?? null;
    }
    // [{name, active, use, windows, front, mono}], `use` is "urgent", "used" or "free", `front` the window the keys are or were in.
    function on(screenName) {
        const monitor = outputOf(screenName)?.id;
        return Shale.desktopsFor(screenName).map(d => {
            const own = windows.filter(w => w.monitor === monitor && w.space === d.name);
            const tiled = own.filter(w => !w.floats);
            return {
                name: d.name,
                active: aimed?.screen === screenName ? d.name === aimed.name : d.letter === d.letter.toLowerCase(),
                use: ({
                        u: "urgent",
                        o: "used"
                    })[d.letter.toLowerCase()] ?? "free",
                windows: own,
                front: own.find(w => w.id === last[monitor + "/" + d.name]) ?? own[0] ?? null,
                mono: tiled.length > 1 && tiled.every(w => w.x === tiled[0].x && w.y === tiled[0].y)
            };
        });
    }
    // Whether a tiled or full-screen window is on the workspace that shows; a floating one leaves the desktop visible around it. Not
    // from Shale's `visible`: that is still true for the old workspace while the switch moves, and nothing asks again after it.
    function covered(screenName) {
        return on(screenName).find(s => s.active)?.windows.some(w => !w.floats) ?? false;
    }
    // The title of a window; that of the one with the keys follows it at once.
    function titleOf(window) {
        if (!window)
            return "";
        const own = window.focused && toplevel && toplevel === known && toplevel.appId === window.app;
        return (own ? toplevel : window).title || nameOf(window.app);
    }
    function iconOf(app) {
        return Quickshell.iconPath(DesktopEntries.heuristicLookup(app)?.icon ?? "", true);
    }
    // The icon a program names, "" when there is none: Qt draws a chequered square for those. A folder that the program brings
    // (?path=) counts only for a name the theme does not have, and only if the file is there.
    function themed(source) {
        const name = iconName(source);
        if (!name)
            return source;
        const own = Quickshell.iconPath(name, true);
        if (own !== "")
            return own;
        const folder = decodeURIComponent(/[?&]path=([^&]*)/.exec(source)?.[1] ?? "");
        if (!folder)
            return "";
        if (!folders[folder])
            Qt.callLater(look, folder);
        const file = folders[folder]?.find(f => f.split("/").pop().replace(/\.(png|svg|xpm)$/, "") === name);
        return file ? "file://" + file : "";
    }
    function iconName(source) {
        return decodeURIComponent(/^image:\/\/icon\/([^?]+)/.exec(source)?.[1] ?? "");
    }
    // The icon files in the folders that programs bring: {folder: [file, ...]}, the largest first.
    property var folders: ({})
    function look(folder) {
        if (folders[folder] || finder.running)
            return;
        finder.folder = folder;
        finder.running = true;
    }
    Process {
        id: finder
        property string folder: ""
        command: ["sh", "-c", 'find -L "$1" -maxdepth 5 -type f \\( -name "*.png" -o -name "*.svg" -o -name "*.xpm" \\) -size -512k -printf "%s\\t%p\\n" 2>/dev/null | sort -rn | head -4000 | cut -f 2-', "sh", folder]
        stdout: StdioCollector {
            onStreamFinished: root.folders = Object.assign({}, root.folders, {
                [finder.folder]: text.split("\n").filter(l => l)
            })
        }
    }
    function nameOf(app) {
        return DesktopEntries.heuristicLookup(app)?.name || app;
    }
    // The workspace that comes next on a display: it counts as the active one until Shale has it, and at most a second.
    property var aimed: null
    function aim(screen, name) {
        aimed = {
            screen,
            name
        };
        late.restart();
    }
    Timer {
        id: late
        interval: 1000
        onTriggered: root.aimed = null
    }
    function go(screenName, name) {
        aim(screenName, name);
        Shale.focus(screenName, name);
    }
    // Its workspace comes with it.
    function goToWindow(id) {
        Quickshell.execDetached([Config.ctl, "run", "shalec", "node", id, "-f"]);
    }

    property string taken: ""
    function take(list) {
        const next = list.filter(w => w.desktop && w.monitor).map(w => {
            const place = Shale.outputs.find(o => o.id === w.monitor.id)?.rectangle ?? {
                x: 0,
                y: 0
            };
            return {
                id: w.id,
                app: w.app_id || "",
                title: w.title || "",
                icon: iconOf(w.app_id || ""),
                x: w.rectangle.x - place.x,
                y: w.rectangle.y - place.y,
                w: w.rectangle.width,
                h: w.rectangle.height,
                floats: w.state === "floating",
                focused: w.focused,
                monitor: w.monitor.id,
                space: w.desktop.name
            };
        });
        const key = JSON.stringify(next);
        known = toplevel;
        if (key === taken)
            return;
        taken = key;
        const front = next.find(w => w.focused);
        if (front)
            last = Object.assign({}, last, {
                [front.monitor + "/" + front.space]: front.id
            });
        windows = next;
    }
    function read(text) {
        try {
            return JSON.parse(text);
        } catch (e) {
            return null;
        }
    }
    // Shale.qml asks for the windows after each report, so after each event; this listens to the answer.
    Connections {
        target: Shale.windowQuery.stdout
        function onStreamFinished() {
            const list = root.read(Shale.windowQuery.stdout.text);
            if (list)
                root.take(list);
        }
    }
    Component.onCompleted: Shale.queryWindows()
    // The places are on the display: they need to know it.
    Connections {
        target: Shale
        function onOutputsChanged() {
            Shale.queryWindows();
        }
        function onMonitorsChanged() {
            if (root.aimed && Shale.desktopsFor(root.aimed.screen).some(d => d.name === root.aimed.name && d.letter === d.letter.toLowerCase()))
                root.aimed = null;
        }
    }

    // Pictures of all windows, also of those on hidden workspaces (as they last drew).
    // Two folders in turn: the pictures of the last time are read while the new ones are written.
    property int turn: 0
    function shoot() {
        if (shooting.running)
            return;
        turn = 1 - turn;
        shooting.running = true;
    }
    Process {
        id: shooting
        command: [Config.ctl, "run", "windows", (Quickshell.env("XDG_RUNTIME_DIR") || "/tmp") + "/quickshell-windows/" + root.turn, "1"]
        stdout: StdioCollector {
            onStreamFinished: {
                const list = root.read(text);
                if (!list)
                    return;
                const stamp = Date.now(), found = {};
                for (const w of list)
                    if (w.shot || root.shots[w.id])
                        found[w.id] = w.shot ? "file://" + w.shot + "?" + stamp : root.shots[w.id];
                root.shots = found;
                root.take(list);
            }
        }
    }
}
