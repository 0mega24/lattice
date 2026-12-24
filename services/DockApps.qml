pragma Singleton
import QtQuick
import Quickshell
import qs.config

// Which apps the dock has: the pinned ones in their order (Config.dockPinned), then the most used, Config.dockApps in all.
Singleton {
    id: root
    readonly property bool fixed: Config.fixed.includes("dockPinned")
    readonly property var pinned: {
        DesktopEntries.applications.values.length; // read again when the list of apps is there
        return Config.dockPinned.map(id => DesktopEntries.byId(id)).filter(e => e);
    }
    readonly property var often: {
        DesktopEntries.applications.values.length;
        if (!Config.dockFrequent)
            return [];
        const ids = Object.entries(Store.launchCounts).sort((a, b) => b[1] - a[1]).map(e => e[0]).filter(id => !has(id));
        return ids.map(id => DesktopEntries.byId(id)).filter(e => e && !e.noDisplay).slice(0, Math.max(0, Config.dockApps - Config.dockPinned.length));
    }
    readonly property var all: pinned.concat(often)
    function has(id) {
        return Config.dockPinned.includes(id);
    }
    function toggle(id) {
        if (!fixed)
            Config.dockPinned = has(id) ? Config.dockPinned.filter(e => e !== id) : Config.dockPinned.concat(id);
    }
    // To place `at` of all that show. A place is only sure among pinned apps, so those in front of it are pinned too.
    function put(id, at) {
        if (fixed)
            return;
        const ids = all.map(e => e.id), was = ids.indexOf(id), rest = ids.filter(e => e !== id);
        const to = Math.max(0, Math.min(rest.length, at - (was >= 0 && was < at ? 1 : 0)));
        const next = rest.slice(0, to).concat(id, rest.slice(to).filter(has));
        // An app that is not here now keeps its pin.
        Config.dockPinned = next.concat(Config.dockPinned.filter(e => !next.includes(e)));
    }
}
