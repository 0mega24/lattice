pragma ComponentBehavior: Bound
import QtQuick
import Quickshell.Services.UPower

// What the machine says (battery on a laptop, messages that wait) and the way to turn it off. A chosen act does not
// run: it waits in `context.action` for the password, which then does that instead of unlocking (shell.qml).
Row {
    id: root
    required property var context
    property bool hints: false
    property color ink: LockTheme.foreground
    property bool open: false
    property int at: 0
    readonly property bool able: LockTheme.parts.includes("power") && context.action !== undefined
    readonly property string chosen: context.action ?? ""
    readonly property var acts: [["suspend", "moon", Tr.t("lock.suspend"), "s"], ["restart", "rotate", Tr.t("lock.restart"), "r"], ["logout", "log-out", Tr.t("lock.logout"), "o"], ["poweroff", "power", Tr.t("lock.poweroff"), "p"]]
    readonly property var act: acts.find(a => a[0] === chosen) ?? null
    readonly property var battery: UPower.displayDevice
    // A desktop computer has no battery, or only that of a mouse.
    readonly property bool charge: LockTheme.parts.includes("battery") && battery.isPresent && battery.isLaptopBattery
    readonly property bool charging: battery.state === UPowerDeviceState.Charging
    readonly property bool low: battery.percentage < 0.15 && !charging
    readonly property int waiting: LockTheme.parts.includes("notifications") ? LockTheme.desktop.waiting ?? 0 : 0
    readonly property bool asked: able || charge || waiting > 0
    spacing: 4

    function choose(name) {
        open = false;
        context.action = name;
    }
    function drop() {
        open = false;
        if (able)
            context.action = "";
    }
    // True when the key was for the menu. Ctrl P opens it; in it, letters are its keys and not the password.
    function key(event) {
        if (!able)
            return false;
        if (event.key === Qt.Key_P && event.modifiers & Qt.ControlModifier) {
            open = !open;
            at = 0;
            return true;
        }
        if (!open)
            return false;
        if (event.key === Qt.Key_Escape)
            open = false;
        else if (event.key === Qt.Key_Left || event.key === Qt.Key_Backtab)
            at = (at + acts.length - 1) % acts.length;
        else if (event.key === Qt.Key_Right || event.key === Qt.Key_Tab)
            at = (at + 1) % acts.length;
        else if (event.key === Qt.Key_Return || event.key === Qt.Key_Enter)
            choose(acts[at][0]);
        else {
            const act = acts.find(a => a[3] === event.text.toLowerCase());
            if (act)
                choose(act[0]);
        }
        return true;
    }

    component Fact: Row {
        id: fact
        property string icon
        property string text
        property color ink: root.ink
        height: 44
        spacing: 7
        leftPadding: 10
        rightPadding: 10
        LockIcon {
            anchors.verticalCenter: parent.verticalCenter
            name: fact.icon
            color: fact.ink
        }
        LockWords {
            anchors.verticalCenter: parent.verticalCenter
            text: fact.text
            color: fact.ink
        }
    }
    Fact {
        visible: root.waiting > 0 && !root.open
        icon: "bell"
        text: root.waiting
    }
    Fact {
        visible: root.charge && !root.open
        readonly property real rest: root.charging ? root.battery.timeToFull : root.battery.timeToEmpty
        icon: root.charging ? "battery-charging" : "battery"
        text: Math.round(root.battery.percentage * 100) + " %" + (rest > 60 ? ", " + Tr.t("time.hm", {
                h: Math.floor(rest / 3600),
                m: Math.floor(rest % 3600 / 60)
            }) : "")
        ink: root.low ? LockTheme.red : root.ink
    }
    Repeater {
        model: root.open ? root.acts : []
        LockButton {
            ink: root.ink
            required property var modelData
            required property int index
            icon: modelData[1]
            word: modelData[2]
            key: modelData[3]
            at: root.at === index
            onEntered: root.at = index
            onClicked: root.choose(modelData[0])
        }
    }
    // The menu, or what was chosen: a click takes it back.
    LockButton {
        ink: root.ink
        visible: root.able
        icon: root.open ? "x" : root.act ? root.act[1] : "power"
        word: root.act && !root.open ? root.act[2] : ""
        key: root.act && !root.open ? "esc" : root.hints && !root.open ? "p" : ""
        lit: root.act !== null && !root.open
        width: word === "" && key !== "" ? 64 : word === "" ? 44 : implicitWidth
        onClicked: root.act ? root.drop() : root.open = !root.open
    }
    // Nobody finds a chosen act later, and restarts the machine with it.
    property int typed: 0
    onTypedChanged: forget.restart()
    Timer {
        id: forget
        interval: 30000
        running: root.chosen !== "" && !root.context.checking || root.open
        onTriggered: root.drop()
    }
}
