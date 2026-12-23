pragma ComponentBehavior: Bound
import QtQuick
import Quickshell
import Quickshell.Io

Item {
    id: root
    readonly property string directory: Quickshell.env("QS_LOCK_CAPTURE_DIR")
    property var snapshots: ({})
    // The screens whose surface shows its snapshot: no capture for the others.
    property var screens: Quickshell.screens
    property int pending: screens.length
    property bool ready: directory === "" || pending === 0

    function finished(name, path, success) {
        if (ready)
            return;
        if (success) {
            const next = Object.assign({}, snapshots);
            next[name] = "file://" + path;
            snapshots = next;
        }
        pending--;
        if (pending <= 0)
            ready = true;
    }

    // Capture is bounded; unavailable screencopy must never prevent locking.
    Timer {
        interval: 2000
        running: !root.ready
        onTriggered: root.ready = true
    }
    Variants {
        model: root.directory ? root.screens : []
        Process {
            id: capture
            required property var modelData
            readonly property string destination: root.directory + "/" + Quickshell.screens.indexOf(modelData) + ".ppm"
            command: [Quickshell.env("QS_LOCK_CAPTURE_HELPER"), "run", "lock-capture", modelData.name, destination]
            running: true
            onExited: (exitCode, exitStatus) => root.finished(modelData.name, destination, exitCode === 0)
        }
    }
}
