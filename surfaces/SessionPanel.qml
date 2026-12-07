import QtQuick
import QtQuick.Layouts
import qs.config
import qs.theme
import qs.services
import qs.components

// Leaving the session. Log out, restart and shut down need a second press of
// the same key within 3 s, so a stray key never powers the machine off.
Panel {
    id: root
    title: "session"
    shortcut: "super ,"
    implicitWidth: Theme.panelNarrow
    keys: [["↑↓", "move"], ["↵", "run"], ["esc", "close"]]
    property string armed: ""
    Timer {
        id: disarm
        interval: 3000
        onTriggered: root.armed = ""
    }
    function confirm(name, action) {
        if (armed === name) {
            action();
            return;
        }
        armed = name;
        disarm.restart();
    }

    Entry {
        key: "l"
        icon: "lock"
        label: "Lock"
        onActivated: Session.lock()
    }
    Entry {
        key: "s"
        icon: "pause-circle"
        label: "Suspend"
        onActivated: Session.suspend()
    }
    Entry {
        key: "o"
        icon: "log-out"
        label: "Log out"
        value: root.armed === "logout" ? "press o again · 3 s" : ""
        valueColor: Colors.red
        selected: root.armed === "logout"
        onActivated: root.confirm("logout", Session.logout)
    }
    Entry {
        key: "r"
        icon: "rotate"
        label: "Restart"
        value: root.armed === "reboot" ? "press r again · 3 s" : ""
        valueColor: Colors.red
        selected: root.armed === "reboot"
        onActivated: root.confirm("reboot", Session.reboot)
    }
    Entry {
        key: "p"
        icon: "power"
        label: "Shut down"
        value: root.armed === "poweroff" ? "press p again · 3 s" : ""
        valueColor: Colors.red
        selected: root.armed === "poweroff"
        onActivated: root.confirm("poweroff", Session.poweroff)
    }
}
