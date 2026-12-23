pragma Singleton
import QtQuick
import Quickshell
import "messages.js" as Messages

// What Shale shows, from its event stream: maps by id, and a new object only for a part that changed. The
// fields are in docs/stream.md of Shale. After a lost connection the last state stays until the next one.
Singleton {
    id: root
    property var screens: ({})
    property var workspaces: ({})
    property var sections: ({})
    property var windows: ({})
    property var focus: ({
            window: null,
            screen: null,
            section: null
        })
    property var session: ({
            locked: false,
            idle: null,
            chord: null,
            config: {
                loads: 0,
                errors: [],
                error_count: 0
            }
        })
    // See summary() in messages.js.
    property var used: ({})
    property var covered: ({})

    // The connectors, by which Quickshell names screens. Empty while there is none.
    property string focusedScreen: ""
    readonly property string primaryScreen: Object.values(screens).find(s => s.primary && s.connected)?.connector ?? ""
    // False while there is no Shale to talk to.
    readonly property alias live: stream.ready
    // From the first idle stage (the dimmed screen) until the next input.
    readonly property bool away: session.idle !== null

    function screenFor(connector) {
        return Object.values(screens).find(s => s.connected && s.connector === connector) ?? null;
    }
    // The first screen stands in while no primary is known, so there is always exactly one.
    function isPrimary(connector) {
        return Quickshell.screens.length < 2 || connector === (primaryScreen || Quickshell.screens[0]?.name);
    }
    // The ids of the sections of a screen, in their order.
    function sectionsOn(connector) {
        const screen = screenFor(connector);
        return screen ? Object.values(sections).filter(s => s.screen === screen.id).sort((a, b) => a.order - b.order).map(s => s.id) : [];
    }
    function shownOn(connector) {
        const screen = screenFor(connector);
        return screen ? Object.values(sections).find(s => s.screen === screen.id && s.shown) ?? null : null;
    }
    function coveredOn(connector) {
        return covered[screenFor(connector)?.id] ?? false;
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
    function showSection(id) {
        const section = sections[id], screen = screens[section?.screen];
        if (screen)
            run(["desktop", screen.connector + "/" + section.name, "-f"]);
    }
    function focusWindow(id) {
        run(["node", String(id), "-f"]);
    }

    function take(message) {
        const parts = Messages.changes(root, message);
        for (const part in parts)
            root[part] = parts[part];
        // Not a binding: between two parts of one message it would find no screen.
        focusedScreen = screens[focus.screen]?.connector ?? "";
        if (!parts.windows)
            return;
        const now = Messages.summary(windows);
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
