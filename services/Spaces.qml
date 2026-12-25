pragma Singleton
import QtQuick
import Quickshell
import Quickshell.Io
import qs.config

// The workspaces of each display with the windows in them, for the bar and the overview, in the words of these two. Of Shale it
// knows only Shale.qml.
Singleton {
    id: root
    // The last window that had the keys, by subspace.
    property var last: ({})
    // Window id -> its picture, as of the last time the overview opened.
    property var shots: ({})

    // [{name, active, use, subspaces}], `use` is "urgent", "used" or "free". Without the windows: a new title changes nothing here.
    function on(screenName) {
        return Shale.workspacesOn(screenName).map(w => {
            const name = Shale.workspaces[w.id]?.name ?? "";
            return {
                name,
                active: aimed?.screen === screenName ? name === aimed.name : w.shown,
                use: w.use || "free",
                subspaces: w.subspaces
            };
        });
    }
    // The same with {windows, front, mono}: `front` is the window the keys are or were in.
    function filled(screenName) {
        return on(screenName).map(space => {
            const own = windowsIn(space).map(w => describe(w, space)).sort((a, b) => a.x - b.x || a.y - b.y);
            const tiled = own.filter(w => !w.floats), front = String(frontIn(space)?.id);
            return Object.assign(space, {
                windows: own,
                front: own.find(w => w.id === front) ?? null,
                mono: tiled.length > 1 && tiled.every(w => w.x === tiled[0].x && w.y === tiled[0].y)
            });
        });
    }
    // The window in front on a display: {app, title, ...}, or null.
    function frontOn(screenName) {
        const space = on(screenName).find(s => s.active), front = Shale.calledOn(screenName) ?? (space ? frontIn(space) : null);
        // Its tab says the title already.
        return front && {
            app: front.app_id,
            title: Config.tabTitles && Shale.tabs[front.id]?.box.width > 0 ? "" : Shale.titleOf(front)
        };
    }
    function windowsIn(space) {
        return Object.values(Shale.windows).filter(w => space.subspaces.includes(Shale.homeOf(w)));
    }
    function frontIn(space) {
        return Shale.frontOf(windowsIn(space), last);
    }
    // {id, app, title, icon, x, y, w, h, floats, space}. The place is on its display.
    function describe(window, space) {
        const place = Shale.monitors[window.monitor]?.box, box = window.box;
        return {
            id: String(window.id),
            app: window.app_id,
            title: Shale.titleOf(window),
            icon: iconOf(window.app_id),
            x: box.x - (place?.x ?? 0),
            y: box.y - (place?.y ?? 0),
            w: box.width,
            h: box.height,
            floats: window.state === "floating" && !window.fullscreen,
            space: space.name
        };
    }
    function titleOf(window) {
        return window ? window.title || nameOf(window.app) : "";
    }
    // The desktop file of a program. A window can have no app id (GLFW on Wayland), and for "" the lookup finds any file.
    function entryOf(app) {
        return app ? DesktopEntries.heuristicLookup(app) : null;
    }
    function iconOf(app) {
        return Quickshell.iconPath(entryOf(app)?.icon ?? "", true);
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
        return entryOf(app)?.name || app;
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
        const space = on(screenName).find(s => s.name === name);
        if (!space)
            return;
        aim(screenName, name);
        Shale.showWorkspace(space);
    }
    // Its workspace comes with it.
    function goToWindow(id) {
        Shale.focusWindow(id);
    }
    function remember() {
        const window = Shale.windows[Shale.focus.window];
        if (!window)
            return;
        const home = Shale.homeOf(window);
        if (last[home] !== window.id)
            last = Object.assign({}, last, {
                [home]: window.id
            });
    }
    Component.onCompleted: remember()
    Connections {
        target: Shale
        function onFocusChanged() {
            root.remember();
        }
        function onSubspacesChanged() {
            if (root.aimed && Shale.workspacesOn(root.aimed.screen).some(w => w.shown && Shale.workspaces[w.id]?.name === root.aimed.name))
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
                if (!text)
                    return;
                const files = JSON.parse(text), stamp = Date.now(), found = {};
                for (const id in Shale.windows) {
                    // A window that turned private keeps no picture from before.
                    const shot = files[id] ? "file://" + files[id] + "?" + stamp : Shale.windows[id].private ? "" : root.shots[id];
                    if (shot)
                        found[id] = shot;
                }
                root.shots = found;
            }
        }
    }
}
