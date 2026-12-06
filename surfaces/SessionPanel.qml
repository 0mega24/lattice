import QtQuick
import QtQuick.Layouts
import qs.config
import qs.theme
import qs.services
import qs.components

// Leaving the session. Reboot and shut down need a second press of the same
// key, so a stray key never powers the machine off.
Panel {
    id: root
    title: "session"
    shortcut: "super ,"
    implicitWidth: Theme.panelNarrow
    keys: [["l", "lock"], ["s", "suspend"], ["⇧ key", "twice to confirm"]]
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
        key: "O"
        icon: "log-out"
        label: root.armed === "logout" ? "Press again to log out" : "Log out"
        valueColor: Colors.yellow
        selected: root.armed === "logout"
        onActivated: root.confirm("logout", Session.logout)
    }
    Entry {
        key: "R"
        icon: "rotate"
        label: root.armed === "reboot" ? "Press again to reboot" : "Reboot"
        selected: root.armed === "reboot"
        onActivated: root.confirm("reboot", Session.reboot)
    }
    Entry {
        key: "S"
        icon: "power"
        label: root.armed === "poweroff" ? "Press again to shut down" : "Shut down"
        selected: root.armed === "poweroff"
        onActivated: root.confirm("poweroff", Session.poweroff)
    }
}
