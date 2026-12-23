pragma ComponentBehavior: Bound
import QtQuick
import Quickshell.Io
import Quickshell.Wayland
import qs.config
import qs.theme
import qs.services
import qs.components

// Leaving the session, made of type: the chosen word stays on one line beside the ring and the others
// slide past it. Each key is the lit letter of its word. What ends the session is held until the ring
// is full, so a stray key never powers the machine off.
Rectangle {
    id: root
    property int at: 0
    property real held: 0
    readonly property real unit: Math.max(0.6, Math.min(height / 900, width / 1440))
    readonly property int windows: ToplevelManager.toplevels.values.length
    readonly property string warning: windows === 0 ? "nothing is open" : windows === 1 ? "one window is still open" : windows + " windows are still open"
    readonly property var acts: [
        {
            key: "l",
            word: "Lock",
            note: "everything keeps running",
            hold: false,
            run: Session.lock
        },
        {
            key: "s",
            word: "Suspend",
            note: "locks first, then sleeps",
            hold: false,
            run: Session.suspend
        },
        {
            key: "o",
            word: "Log out",
            note: warning,
            hold: true,
            run: Session.logout
        },
        {
            key: "r",
            word: "Restart",
            note: warning,
            hold: true,
            run: Session.reboot
        },
        {
            key: "p",
            word: "Power off",
            note: warning,
            hold: true,
            run: Session.poweroff
        }
    ]
    readonly property var act: acts[at]
    readonly property color tone: act.hold ? Colors.red : Colors.accent

    color: Colors.alpha(Colors.ground, Config.sessionDim)
    opacity: 0
    Component.onCompleted: opacity = 1
    Behavior on opacity {
        NumberAnimation {
            duration: Motion.moderate2
        }
    }

    function choose(i) {
        if (!hold.running && i !== at) {
            at = i;
            held = 0;
        }
    }
    function start(i) {
        choose(i);
        if (hold.running)
            return;
        back.stop();
        if (acts[i].hold && Config.sessionHold > 0) {
            hold.start();
            return;
        }
        acts[i].run();
    }
    function release() {
        if (!hold.running)
            return;
        hold.stop();
        back.start();
    }
    function handleKey(event) {
        const k = event.key, n = acts.length, i = acts.findIndex(a => a.key === event.text.toLowerCase());
        if (event.modifiers & (Qt.ControlModifier | Qt.AltModifier | Qt.MetaModifier))
            return false;
        if (event.isAutoRepeat && (i >= 0 || [Qt.Key_Return, Qt.Key_Enter, Qt.Key_Space].includes(k)))
            return true;
        if (k === Qt.Key_Down || k === Qt.Key_J || k === Qt.Key_Tab)
            choose((at + 1) % n);
        else if (k === Qt.Key_Up || k === Qt.Key_K || k === Qt.Key_Backtab)
            choose((at + n - 1) % n);
        else if (k === Qt.Key_Return || k === Qt.Key_Enter || k === Qt.Key_Space)
            start(at);
        else if (i >= 0)
            start(i);
        else
            return false;
        return true;
    }
    function handleRelease(event) {
        if (!event.isAutoRepeat)
            release();
    }
    NumberAnimation {
        id: hold
        target: root
        property: "held"
        to: 1
        duration: Config.sessionHold * (1 - root.held)
        onFinished: root.act.run()
    }
    NumberAnimation {
        id: back
        target: root
        property: "held"
        to: 0
        duration: Motion.moderate2
    }

    FileView {
        id: up
        path: "/proc/uptime"
        blockLoading: true
    }
    Connections {
        target: Clock
        function onDateChanged() {
            up.reload();
        }
    }
    MouseArea {
        anchors.fill: parent
        onClicked: ShellState.close()
    }

    // The time, barely there.
    Label {
        x: 96 * root.unit
        y: 10 * root.unit
        text: DeepClock.text
        font.family: DeepClock.face.family
        font.weight: Font.DemiBold
        font.pixelSize: 260 * root.unit
        font.letterSpacing: 260 * root.unit * Config.clockSpacing
        color: Colors.alpha(Colors.ink, 0.05)
    }

    // The line that never moves: the mark, the chosen word and the middle of the ring.
    Rectangle {
        x: 112 * root.unit
        y: parent.height / 2 - height / 2
        width: 14 * root.unit
        height: width
        radius: width / 2 // round: mark
        color: root.tone
        Behavior on color {
            ColorAnimation {
                duration: Motion.fast2
            }
        }
    }
    Item {
        id: words
        readonly property real big: 132 * root.unit
        readonly property real small: 60 * root.unit
        x: 152 * root.unit
        y: parent.height / 2 - big / 2 - root.at * small
        Behavior on y {
            NumberAnimation {
                duration: Motion.moderate2
                easing.type: Easing.BezierSpline
                easing.bezierCurve: Motion.enter
            }
        }
        Repeater {
            model: root.acts.length
            Item {
                id: line
                required property int index
                readonly property var spec: root.acts[index]
                readonly property bool on: index === root.at
                // 0 a small line, 1 the chosen one.
                property real lift: on ? 1 : 0
                Behavior on lift {
                    NumberAnimation {
                        duration: Motion.moderate2
                        easing.type: Easing.BezierSpline
                        easing.bezierCurve: Motion.enter
                    }
                }
                y: index * words.small + (index > root.at ? words.big - words.small : 0)
                width: word.width
                height: on ? words.big : words.small
                Behavior on y {
                    NumberAnimation {
                        duration: Motion.moderate2
                        easing.type: Easing.BezierSpline
                        easing.bezierCurve: Motion.enter
                    }
                }
                KeyText {
                    id: word
                    anchors.verticalCenter: parent.verticalCenter
                    words: line.spec.word
                    key: line.spec.key
                    litColor: line.on ? root.tone : Colors.ink
                    // Drawn large and scaled down, so the letters are made once.
                    transformOrigin: Item.Left
                    scale: 0.36 + 0.64 * line.lift
                    font.pixelSize: 104 * root.unit
                    font.weight: Font.DemiBold
                    font.letterSpacing: -2 * root.unit
                    color: line.on ? Colors.ink : Colors.faint
                }
                MouseArea {
                    width: word.width * word.scale
                    height: parent.height
                    hoverEnabled: true
                    cursorShape: Qt.PointingHandCursor
                    // A real move of the pointer, not a word that slides under it.
                    property point last: Qt.point(-1, -1)
                    onPositionChanged: m => {
                        const p = mapToItem(root, m.x, m.y);
                        if (last.x >= 0 && Math.abs(p.x - last.x) + Math.abs(p.y - last.y) > 2)
                            root.choose(line.index);
                        last = Qt.point(p.x, p.y);
                    }
                    onExited: last = Qt.point(-1, -1)
                    onPressed: root.start(line.index)
                    onReleased: root.release()
                    onCanceled: root.release()
                }
            }
        }
    }

    Item {
        id: ring
        readonly property real reach: 184 * root.unit
        x: parent.width - (120 + 200) * root.unit - width / 2
        y: parent.height / 2 - height / 2
        width: 2 * reach
        height: width
        Repeater {
            model: 60
            Rectangle {
                required property int index
                readonly property bool full: index < root.held * 60
                readonly property real turn: index * 6 * Math.PI / 180
                x: ring.reach * (1 + Math.sin(turn)) - width / 2
                y: ring.reach * (1 - Math.cos(turn)) - height / 2
                width: (full ? 10 : 5) * root.unit
                height: width
                radius: width / 2 // round: dot
                color: full ? root.tone : Colors.faint
            }
        }
        Column {
            anchors.centerIn: parent
            Label {
                anchors.horizontalCenter: parent.horizontalCenter
                text: "Up for"
                color: Colors.dim
            }
            Label {
                anchors.horizontalCenter: parent.horizontalCenter
                readonly property int minutes: Math.floor(parseFloat(up.text()) / 60)
                text: Math.floor(minutes / 60) + ":" + String(minutes % 60).padStart(2, "0")
                font.pixelSize: 72 * root.unit
                font.weight: Font.DemiBold
            }
            Label {
                anchors.horizontalCenter: parent.horizontalCenter
                text: root.act.note
                color: Colors.dim
            }
        }
    }

    KeyHints {
        x: 152 * root.unit
        y: parent.height - 72 * root.unit
        width: parent.width / 2
        spacing: 18
        keys: [["j k", "move"], ["enter", root.act.hold && Config.sessionHold > 0 ? "hold to confirm" : "run"], ["esc", "back"]].concat(Config.keyLabels === "quiet" ? [["lit letter", "straight to it"]] : root.acts.map(a => [a.key, a.word.toLowerCase()]))
        run: ({
                "esc": () => ShellState.close()
            })
    }
}
