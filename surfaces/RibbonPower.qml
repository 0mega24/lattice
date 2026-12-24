pragma ComponentBehavior: Bound
import QtQuick
import Quickshell.Wayland
import qs.config
import qs.theme
import qs.services

// Leaving the session. What ends it is held until its row is full, so a stray key never powers the machine off.
Column {
    id: root
    property var panel
    spacing: 2
    readonly property int windows: ToplevelManager.toplevels.values.length
    readonly property string warning: windows === 0 ? "nothing is open" : windows === 1 ? "closes one window" : "closes " + windows + " windows"
    readonly property var acts: [["l", "lock", "Lock", "everything goes on", Session.lock], ["s", "moon", "Sleep", "locks first", Session.suspend], ["o", "log-out", "Log out", "", Session.logout], ["r", "rotate", "Restart", "", Session.reboot], ["p", "power", "Power off", "", Session.poweroff]]
    property int at: -1
    property real held: 0
    function start(i) {
        if (hold.running)
            return;
        if (i !== at)
            held = 0;
        at = i;
        back.stop();
        if (i > 1 && Config.sessionHold > 0)
            hold.start();
        else
            acts[i][4]();
    }
    function letGo() {
        if (!hold.running)
            return;
        hold.stop();
        back.start();
    }
    NumberAnimation {
        id: hold
        target: root
        property: "held"
        to: 1
        duration: Config.sessionHold * (1 - root.held)
        onFinished: root.acts[root.at][4]()
    }
    NumberAnimation {
        id: back
        target: root
        property: "held"
        to: 0
        duration: Motion.moderate2
    }
    Repeater {
        model: root.acts.length
        RibbonRow {
            id: row
            required property int index
            readonly property var act: root.acts[index]
            readonly property bool holds: index > 1 && Config.sessionHold > 0
            function startHold() {
                root.start(index);
            }
            panel: root.panel
            height: Math.round(1.3 * root.panel.rowTall)
            key: act[0]
            icon: act[1]
            words: act[2]
            live: focused || index === root.at && root.held > 0
            about: holds ? live ? "hold it" : root.warning : act[3]
            held: index === root.at ? root.held : 0
            onPressed: if (holds)
                startHold()
            onReleased: root.letGo()
            onUsed: if (!holds)
                startHold()
        }
    }
}
