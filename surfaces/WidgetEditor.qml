pragma ComponentBehavior: Bound
import QtQuick
import qs.config
import qs.theme
import qs.services
import qs.components

// Arranging the desktop widgets: drag them, or select with tab and move with the arrows. The line below the bar has the screens and
// what there is to add; a second one comes with what is chosen. A click beside everything ends it.
Item {
    id: root
    required property var screen
    property bool shown: false
    // How far the lines are out of the bar.
    property real out: shown && ready ? 1 : 0
    property bool ready: false
    Component.onCompleted: ready = true
    Behavior on out {
        Unfold {}
    }
    readonly property int letters: Math.round(Config.controlsText * Config.textScale)
    readonly property real past: Theme.radiusPiece + 50
    readonly property real tall: Math.round(Config.launcherHeight * Config.textScale)
    // The big clock is chosen; where it is hidden on this wallpaper the small one stands for it.
    readonly property bool deep: big && Widgets.selected.length === 1 && (Widgets.selected[0] === "deep" || Widgets.find(Widgets.selected[0])?.item === "clock")
    readonly property bool many: Widgets.selected.length > 1
    // One widget is chosen that can go behind a layer of this picture.
    readonly property var layered: {
        const w = !deep && !many && Widgets.layers.length > 1 ? Widgets.find(Widgets.selected[0]) : null;
        return w && ShellState.sameScreen(Widgets.screenFor(w.screen), DeepClock.screen) ? w : null;
    }
    function turnGraph() {
        const all = ["off", "behind"].concat(DeepClock.names.filter(n => DeepClock.cuts[n]), ["front"]);
        Config.loadLayer = all[(all.indexOf(Config.loadLayer) + 1) % all.length];
    }
    // The big clock is on this screen, or could be.
    readonly property bool big: DeepClock.wanted && ShellState.sameScreen(DeepClock.screen, screen)

    function handleKey(event) {
        const k = event.key, by = event.modifiers & Qt.ShiftModifier ? 10 : 1;
        if (event.modifiers & (Qt.ControlModifier | Qt.AltModifier))
            return false;
        const kind = Widgets.kinds.find(d => d[2] === event.text.toLowerCase());
        if (k === Qt.Key_Tab || k === Qt.Key_Backtab)
            Widgets.next(k === Qt.Key_Tab ? 1 : -1, screen);
        else if (k === Qt.Key_Left || k === Qt.Key_H)
            Widgets.nudge(-by, 0);
        else if (k === Qt.Key_Right || k === Qt.Key_L)
            Widgets.nudge(by, 0);
        else if (k === Qt.Key_Up || k === Qt.Key_K)
            Widgets.nudge(0, -by);
        else if (k === Qt.Key_Down || k === Qt.Key_J)
            Widgets.nudge(0, by);
        else if (k >= Qt.Key_1 && k <= Qt.Key_9)
            Widgets.toScreen(k - Qt.Key_1);
        else if (k === Qt.Key_X || k === Qt.Key_Delete)
            Widgets.remove();
        else if (k === Qt.Key_Return || k === Qt.Key_Enter)
            ShellState.close();
        else if (layered && k === Qt.Key_B)
            Widgets.setLayer(layered.id, Widgets.layers[(Widgets.layers.indexOf(layered.layer) + 1) % Widgets.layers.length]);
        else if (big && k === Qt.Key_B)
            DeepClock.cycle();
        else if (big && (k === Qt.Key_Plus || k === Qt.Key_Equal))
            DeepClock.grow(1.05);
        else if (big && k === Qt.Key_Minus)
            DeepClock.grow(1 / 1.05);
        else if (big && event.text === "]")
            DeepClock.widen(1);
        else if (big && event.text === "[")
            DeepClock.widen(-1);
        else if (big && k === Qt.Key_0)
            DeepClock.reset();
        else if (k === Qt.Key_G && ShellState.sameScreen(DeepClock.screen, screen))
            turnGraph();
        else if (kind)
            Widgets.toggle(kind[0], screen);
        else
            return false;
        return true;
    }

    SelectArea {
        anchors.fill: parent
        enabled: root.shown
        screen: root.screen
    }

    // Out of the bar, and behind it on the way. While something is dragged the lines are out of its way.
    Item {
        y: Theme.barHeight + Theme.barInset
        width: parent.width
        height: root.tall + (root.tall + Config.pieceGap) * second.out
        clip: root.out < 1
        opacity: Widgets.drag.x || Widgets.drag.y ? 0.25 : 1
        Behavior on opacity {
            NumberAnimation {
                duration: Motion.moderate1
            }
        }
        // No click between the pieces goes to the widgets.
        MouseArea {
            anchors.fill: parent
        }
        // What there is.
        Item {
            id: first
            y: (root.out - 1) * height
            width: parent.width
            height: root.tall
            opacity: Math.min(1, 2 * root.out)
            WidgetSlice {
                id: title
                width: implicitWidth
                letters: root.letters
                words: Tr.t("widgets.title")
                strong: true
                told: true
                past: root.past
                // The screens as they stand.
                Item {
                    id: map
                    readonly property var all: Widgets.screens
                    readonly property real west: Math.min(...all.map(s => s.x))
                    readonly property real north: Math.min(...all.map(s => s.y))
                    readonly property real unit: (root.tall - 14) / Math.max(1, ...all.map(s => s.y + s.height - north))
                    y: 7
                    visible: all.length > 1
                    width: Math.max(...all.map(s => s.x + s.width - west)) * unit
                    height: root.tall - 14
                    Repeater {
                        model: map.all
                        Rectangle {
                            id: tile
                            required property int index
                            required property var modelData
                            readonly property bool here: ShellState.sameScreen(modelData, root.screen)
                            x: (modelData.x - map.west) * map.unit
                            y: (modelData.y - map.north) * map.unit
                            width: modelData.width * map.unit - 2
                            height: modelData.height * map.unit - 2
                            radius: 4
                            color: here ? Colors.accent : Colors.alpha(Colors.glassInk, tileMouse.containsMouse ? 0.26 : 0.14)
                            Label {
                                anchors.centerIn: parent
                                use: "key"
                                text: tile.index + 1
                                font.pixelSize: Math.min(root.letters, tile.height)
                                color: tile.here ? Colors.onAccent : Colors.glassInk
                            }
                            MouseArea {
                                id: tileMouse
                                anchors.fill: parent
                                hoverEnabled: true
                                cursorShape: Qt.PointingHandCursor
                                onClicked: Widgets.toScreen(tile.index)
                            }
                        }
                    }
                }
            }
            Row {
                id: kinds
                x: title.width
                width: done.x - x
                height: parent.height
                // The graph lies on the first screen only.
                readonly property bool graph: ShellState.sameScreen(DeepClock.screen, root.screen)
                readonly property real part: width / (Widgets.kinds.length + (graph ? 1 : 0))
                Repeater {
                    model: Widgets.kinds
                    WidgetSlice {
                        required property var modelData
                        width: kinds.part
                        letters: root.letters
                        key: modelData[2]
                        icon: modelData[3]
                        words: modelData[1]
                        on: Widgets.has(modelData[0], root.screen)
                        onUsed: Widgets.toggle(modelData[0], root.screen)
                    }
                }
                WidgetSlice {
                    visible: kinds.graph
                    width: kinds.part
                    letters: root.letters
                    key: "g"
                    icon: "activity"
                    words: ({
                            near: Tr.t("widgets.graphNear"),
                            middle: Tr.t("widgets.graphMiddle"),
                            far: Tr.t("widgets.graphFar"),
                            front: Tr.t("widgets.graphFront")
                        })[Config.loadLayer] ?? Tr.t("widgets.graph")
                    on: Config.loadLayer !== "off"
                    onUsed: root.turnGraph()
                }
            }
            WidgetSlice {
                id: done
                x: parent.width - width
                width: implicitWidth
                letters: root.letters
                icon: "check"
                words: Tr.t("widgets.done")
                strong: true
                pastRight: root.past
                onUsed: ShellState.close()
            }
        }
        // What is chosen, and what can be done with it.
        Item {
            id: second
            property real out: root.shown && root.ready && Widgets.selected.length > 0 ? 1 : 0
            Behavior on out {
                Unfold {}
            }
            y: first.y + root.tall + Config.pieceGap - (1 - out) * root.tall / 2
            width: parent.width
            height: root.tall
            visible: out > 0
            opacity: out
            WidgetSlice {
                id: name
                width: implicitWidth
                letters: root.letters
                words: root.deep ? Tr.t("widgets.clock") : root.many ? Tr.t("widgets.many", {
                    n: Widgets.selected.length
                }) : Widgets.kinds.find(k => k[0] === Widgets.find(Widgets.selected[0])?.item)?.[1] ?? ""
                strong: true
                told: true
                past: root.past
            }
            Row {
                id: deeds
                x: name.width
                height: parent.height
                Repeater {
                    id: layers
                    readonly property int now: DeepClock.choices.indexOf(DeepClock.layer)
                    model: root.deep ? [["auto", Tr.t("widgets.behind")], ["near", Tr.t("widgets.near")], ["middle", Tr.t("widgets.middle")], ["far", Tr.t("widgets.far")], ["front", Tr.t("widgets.front")], ["off", Tr.t("widgets.off")]].filter(l => DeepClock.choices.includes(l[0])) : []
                    WidgetSlice {
                        required property var modelData
                        required property int index
                        width: implicitWidth
                        letters: root.letters
                        // The key goes to the next one.
                        key: index === (layers.now + 1) % DeepClock.choices.length ? "b" : ""
                        words: modelData[1]
                        on: DeepClock.layer === modelData[0]
                        onUsed: DeepClock.set({
                            layer: modelData[0]
                        })
                    }
                }
                Repeater {
                    model: root.layered ? Widgets.layers : []
                    WidgetSlice {
                        required property string modelData
                        required property int index
                        readonly property int now: Widgets.layers.indexOf(root.layered?.layer)
                        width: implicitWidth
                        letters: root.letters
                        key: index === (now + 1) % Widgets.layers.length ? "b" : ""
                        words: ({
                                subject: Tr.t("widgets.behind"),
                                near: Tr.t("widgets.near"),
                                middle: Tr.t("widgets.middle"),
                                far: Tr.t("widgets.far")
                            })[modelData] ?? Tr.t("widgets.front")
                        on: index === now
                        onUsed: Widgets.setLayer(root.layered.id, modelData)
                    }
                }
                WidgetStep {
                    visible: root.deep
                    width: implicitWidth
                    letters: root.letters
                    words: Tr.t("widgets.size")
                    value: Math.round(DeepClock.place.size * 100) + " %"
                    less: "-"
                    greater: "+"
                    onStepped: by => DeepClock.grow(by > 0 ? 1.05 : 1 / 1.05)
                }
                WidgetStep {
                    visible: root.deep && DeepClock.masked
                    width: implicitWidth
                    letters: root.letters
                    words: Tr.t("widgets.outline")
                    value: String(DeepClock.outline)
                    less: "["
                    greater: "]"
                    onStepped: by => DeepClock.widen(by)
                }
                WidgetSlice {
                    visible: root.deep
                    width: implicitWidth
                    letters: root.letters
                    key: "0"
                    icon: "rotate"
                    words: Tr.t("widgets.reset")
                    onUsed: DeepClock.reset()
                }
            }
            WidgetSlice {
                x: deeds.x + deeds.width
                width: gone.x - x
                letters: root.letters
                told: true
                Label {
                    height: root.tall
                    width: Math.min(implicitWidth, Math.max(0, gone.x - deeds.x - deeds.width - 48))
                    text: root.deep && !DeepClock.on ? DeepClock.why : Tr.t("widgets.how")
                    font.pixelSize: root.letters
                    color: Colors.glassDim
                }
            }
            WidgetSlice {
                id: gone
                // The clock has "off".
                visible: !root.deep
                x: parent.width - width
                width: visible ? implicitWidth : 0
                letters: root.letters
                key: "x"
                icon: "trash"
                words: Tr.t("widgets.remove")
                pastRight: root.past
                onUsed: Widgets.remove()
            }
        }
    }
}
