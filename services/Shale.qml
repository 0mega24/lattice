pragma Singleton
import QtQuick
import Quickshell
import qs.config
import "messages.js" as Messages

// What Shale shows, from its event stream: maps by id, and a new object only for a part that changed. The
// fields are in docs/stream.md of Shale. After a lost connection the last state stays until the next one.
Singleton {
    id: root
    property var monitors: ({})
    property var workspaces: ({})
    property var subspaces: ({})
    property var windows: ({})
    property var focus: ({
            window: null,
            monitor: null,
            subspace: null
        })
    property var session: ({
            locked: false,
            idle: null,
            chain: null,
            config: {
                loads: 0,
                errors: [],
                error_count: 0
            }
        })
    // Shale's own Overview: null while it is closed, and then there are no cards and no small workspaces (thumbnails).
    property var overview: null
    property var thumbnails: ({})
    property var cards: ({})
    // The windows that share a cell, by the id of the window.
    property var tabs: ({})
    // A window that the keys move (`shalec node --pick-place`), null while there is none.
    property var pick_place: null
    // See summary() in messages.js.
    property var used: ({})
    property var covered: ({})

    // The connectors, by which Quickshell names its screens. Empty while there is none.
    property string focusedScreen: ""
    readonly property string primaryScreen: Object.values(monitors).find(s => s.primary && s.in_use)?.connector ?? ""
    // False while there is no Shale to talk to.
    readonly property alias live: stream.ready
    // From the first idle stage (the dimmed screen) until the next input.
    readonly property bool away: session.idle !== null
    // The keyboard with the last key: { layout, layouts, capslock, numlock }. Null without one, and with a Shale that does not say.
    readonly property var keyboard: session.keyboard ?? null
    // Shale ended an Xwayland that hung, and with it every X11 program, while this shell was connected.
    signal xwaylandEnded

    function screenFor(connector) {
        return Object.values(monitors).find(s => s.in_use && s.connector === connector) ?? null;
    }
    // The first screen stands in while no primary is known, so there is always exactly one.
    function isPrimary(connector) {
        return Quickshell.screens.length < 2 || connector === (primaryScreen || Quickshell.screens[0]?.name);
    }
    // See shownOn() and workspacesOn() in messages.js.
    function shownOn(connector) {
        return Messages.shownOn(subspaces, screenFor(connector)?.id, focus.subspace);
    }
    function workspacesOn(connector) {
        return Messages.workspacesOn(subspaces, screenFor(connector)?.id, used);
    }
    function thumbnailsOn(connector) {
        return Messages.thumbnailsOn(thumbnails, subspaces, screenFor(connector)?.id);
    }
    function cardsOn(connector) {
        const screen = screenFor(connector);
        return screen ? Messages.cardsOn(root, screen) : [];
    }
    // A tiled or full-screen window is on it; a floating one leaves the desktop visible around it.
    function coveredOn(connector) {
        return Messages.subspacesOn(subspaces, screenFor(connector)?.id).some(s => s.shown && covered[s.id]);
    }
    // Layer-shell windows are placed inside the part without the underscan: that part, from the corner of the screen.
    function areaOf(screen) {
        const s = screenFor(screen?.name);
        return s ? {
            x: s.area.x - s.box.x,
            y: s.area.y - s.box.y,
            width: s.area.width,
            height: s.area.height
        } : {
            x: 0,
            y: 0,
            width: screen?.width ?? 1,
            height: screen?.height ?? 1
        };
    }

    // See run() in Stream.qml.
    function run(args, then) {
        stream.run(args, then);
    }
    // See homeOf() in messages.js.
    function homeOf(window) {
        return Messages.homeOf(window, subspaces);
    }
    // One of workspacesOn(). The focus stays in it when it is there. By id: two subspaces on one screen can have the
    // same name.
    function showWorkspace(workspace) {
        const subspace = workspace.subspaces.includes(focus.subspace) ? focus.subspace : workspace.subspaces[0];
        run(["subspace", "0x" + subspace.toString(16), "-f"]);
    }
    // See calledOn() in messages.js.
    function calledOn(connector) {
        return Messages.calledOn(windows, screenFor(connector), focus.window);
    }
    // See frontOf() in messages.js.
    function frontOf(own, last) {
        return Messages.frontOf(own, subspaces, last);
    }
    // What may be written for a window. Empty for a private one: a recording has it black, but has the text of the
    // shell. The caller then names the app.
    function titleOf(window) {
        return window?.private && Config.hidePrivateTitles ? "" : window?.title ?? "";
    }
    function focusWindow(id) {
        run(["node", String(id), "-f"]);
    }

    function take(message) {
        const parts = Messages.changes(root, message), hangs = session.xwayland_hangs;
        for (const part in parts)
            root[part] = parts[part];
        // Not a binding: between two parts of one message it would find no monitor.
        focusedScreen = monitors[focus.monitor]?.connector ?? "";
        // Not live yet: the first state of a connection has the count of before. An older Shale has none.
        if (live && session.xwayland_hangs > hangs)
            xwaylandEnded();
        if (!parts.windows && !parts.subspaces)
            return;
        const now = Messages.summary(windows, subspaces, monitors);
        for (const part in now) {
            if (!Messages.same(now[part], root[part]))
                root[part] = now[part];
        }
    }
    Stream {
        id: stream
        onReceived: message => root.take(message)
    }
}
