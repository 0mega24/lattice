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
    // For the head of the piece: it holds for all that end the session.
    readonly property string said: windows === 0 ? "" : Tr.t("power.closes", {
        n: windows
    })
    readonly property var acts: [["l", "lock", Tr.t("power.lock"), Tr.t("power.lock.about"), Session.lock], ["s", "pause-circle", Tr.t("power.sleep"), Tr.t("power.sleep.about"), Session.suspend], ["o", "log-out", Tr.t("power.logout"), "", Session.logout], ["r", "rotate", Tr.t("power.restart"), "", Session.reboot], ["p", "power", Tr.t("power.off"), "", Session.poweroff]]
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
            height: Math.round(1.1 * root.panel.rowTall)
            key: act[0]
            icon: act[1]
            words: act[2]
            live: focused || index === root.at && root.held > 0
            about: !holds ? act[3] : live ? Tr.t("power.hold") : ""
            held: index === root.at ? root.held : 0
            onPressed: if (holds)
                startHold()
            onReleased: root.letGo()
            onUsed: if (!holds)
                startHold()
        }
    }
}
