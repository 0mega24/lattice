pragma Singleton
import QtQuick
import Quickshell
import Quickshell.Io
import Quickshell.Bluetooth
import qs.config

// Bluetooth power. Turning it on first lifts an rfkill soft block (the
// laptop's radio switch, or a previous "rfkill block"), which otherwise
// makes BlueZ refuse to power the adapter.
Singleton {
    id: root
    readonly property var adapter: Bluetooth.defaultAdapter
    readonly property bool enabled: adapter?.enabled ?? false
    property bool pending: false
    function setEnabled(on) {
        if (!on) {
            if (adapter)
                adapter.enabled = false;
            return;
        }
        pending = true;
        unblock.running = true;
    }
    function toggle() {
        setEnabled(!enabled);
    }
    Process {
        id: unblock
        command: ["rfkill", "unblock", "bluetooth"]
        onExited: retry.restart()
    }
    // BlueZ needs a moment to see the radio after the block lifts.
    Timer {
        id: retry
        interval: 400
        property int tries: 0
        onTriggered: {
            if (root.adapter)
                root.adapter.enabled = true;
            if (!root.enabled && ++tries < 5)
                restart();
            else {
                tries = 0;
                root.pending = false;
                if (!root.enabled)
                    ShellState.tell("bluetooth", Tr.t("ribbon.bluetooth"), Tr.t("told.btOff"), "");
            }
        }
    }
}
