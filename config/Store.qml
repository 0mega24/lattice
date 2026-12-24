pragma Singleton
pragma ComponentBehavior: Bound
import QtQuick
import Quickshell
import Quickshell.Io

// Named Store, not State: QtQuick.State would shadow it. Values the shell derives or counts, kept in $XDG_STATE_HOME so the config
// folder holds only hand-written settings. Never edited by hand.
Singleton {
    id: root

    // Wallpaper colours from gowall: neutrals take the base tone's hue, the accent the seed.
    property string seedColor: "#9ebad1"
    property string baseColor: "#1e2021"
    property var launchCounts: ({})
    // The colour picked to lead the palette, by wallpaper file name (the wallpaper picker).
    property var wallpaperLeads: ({})
    // Resolved colours for the lock process and Shale.
    property var palette: ({})
    // What the lock shows of the desktop (shell.qml).
    property var desktop: ({})
    // How full the battery was: [time, percent], a point for each change, of the last day (services/Switches.qml).
    property var batteryLog: []
    // What the user wants to be told, and notes (services/Agenda.qml).
    property var reminders: []
    property bool ready: false

    readonly property var keys: ["seedColor", "baseColor", "launchCounts", "wallpaperLeads", "palette", "desktop", "batteryLog", "reminders"]
    readonly property string dir: (Quickshell.env("XDG_STATE_HOME") || Quickshell.env("HOME") + "/.local/state") + "/lattice"

    function recordLaunch(id) {
        const counts = Object.assign({}, launchCounts);
        counts[id] = (counts[id] || 0) + 1;
        launchCounts = counts;
    }
    function save() {
        const data = {};
        for (const key of keys)
            data[key] = root[key];
        store.setText(JSON.stringify(data, null, 2) + "\n");
    }
    property Timer saveTimer: Timer {
        interval: 500
        onTriggered: root.save()
    }
    Component.onCompleted: {
        for (const key of keys)
            root[key + "Changed"].connect(() => {
                if (root.ready)
                    saveTimer.restart();
            });
    }
    property FileView store: FileView {
        path: root.dir + "/state.json"
        printErrors: false
        onLoaded: {
            try {
                const data = JSON.parse(text());
                for (const key of root.keys)
                    if (data[key] !== undefined && typeof data[key] === typeof root[key])
                        root[key] = data[key];
            } catch (e) {
                console.warn("lattice: state.json unreadable, starting fresh:", e);
            }
            root.ready = true;
        }
        onLoadFailed: {
            Quickshell.execDetached(["mkdir", "-p", root.dir]);
            root.ready = true;
        }
    }
}
