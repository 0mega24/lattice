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
        id: way
        Reveal {
            open: way.targetValue > 0
        }
    }
    readonly property int letters: Math.round(Config.controlsText * Config.textScale)
    readonly property real past: Theme.radiusPiece + 50
    readonly property real tall: Math.round(Config.launcherHeight * Config.textScale)
    // The big clock is chosen; where it is hidden on this wallpaper the small one stands for it.
    readonly property bool deep: big && Widgets.selected.length === 1 && (Widgets.selected[0] === "deep" || Widgets.find(Widgets.selected[0])?.item === "clock")
    readonly property bool many: Widgets.selected.length > 1
    // One widget is chosen that can go behind a layer of this picture.
    readonly property var layered: {
        const w = !deep && !many && Widgets.layers.length > 3 ? Widgets.find(Widgets.selected[0]) : null;
        return w && DeepClock.shownOn(Widgets.screenFor(w.screen)?.name ?? "") && w.item !== "shortcuts" ? w : null;
    }
    // The line for what moves in the wallpaper takes the place of the one for a widget.
    property bool scene: false
    readonly property var chosen: Widgets.selected
    onChosenChanged: if (chosen.length)
        scene = false
    onShownChanged: if (!shown)
        scene = false
    function openScene() {
        Widgets.selected = [];
        scene = !scene;
    }
    function turn(list, now, by) {
        return list[(Math.max(0, list.indexOf(now)) + by + list.length) % list.length];
    }
    readonly property var depths: ["depth", "front"].concat(["subject"].concat(DeepClock.names).filter(n => DeepClock.cuts[n]))
    readonly property var shows: ["main", "all", "others"]
    // What each key of that line does.
    readonly property var deeds: ({
            "[": () => Stage.set({
                    effect: turn(Stage.effects, Stage.now.effect, -1)
                }),
            "]": () => Stage.set({
                    effect: turn(Stage.effects, Stage.now.effect, 1)
                }),
            "-": () => addAmount(-1),
            "+": () => addAmount(1),
            "=": () => addAmount(1),
            "b": () => Stage.set({
                    layer: turn(depths, Stage.now.layer, 1)
                }),
            "p": () => Config.effectPointer = !Config.effectPointer,
            ",": () => Config.parallax = Math.max(0, Config.parallax - 1),
            ".": () => Config.parallax = Math.min(10, Config.parallax + 1),
            "t": () => Config.effectScreens = turn(shows, Config.effectScreens, 1),
            "0": () => Stage.setAlone(!Stage.alone)
        })
    function addAmount(by) {
        Stage.set({
            amount: Math.round(100 * Math.max(0.05, Math.min(1, Stage.now.amount + by * 0.1))) / 100
        });
    }
    function turnGraph() {
        const all = ["off", "depth", "behind"].concat(DeepClock.names.filter(n => DeepClock.cuts[n]), ["front"]);
        Config.loadLayer = all[(all.indexOf(Config.loadLayer) + 1) % all.length];
    }
    // The big clock is on this screen, or could be.
    readonly property bool big: DeepClock.wanted && ShellState.sameScreen(DeepClock.screen, screen)

    function handleKey(event) {
        const k = event.key, by = event.modifiers & Qt.ShiftModifier ? 10 : 1;
        if (event.modifiers & (Qt.ControlModifier | Qt.AltModifier))
            return false;
        const kind = Widgets.kinds.find(d => d[2] === event.text.toLowerCase());
        if (event.text === "e")
            openScene();
        else if (scene && deeds[event.text])
            deeds[event.text]();
        else if (k === Qt.Key_Tab || k === Qt.Key_Backtab)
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
            Widgets.setLayer(layered.id, turn(Widgets.layers, Widgets.layerOf(layered), 1));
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
            Anim {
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
                readonly property real part: width / (Widgets.kinds.length + (graph ? 2 : 1))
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
                            depth: Tr.t("widgets.graphDepth"),
                            near: Tr.t("widgets.graphNear"),
                            middle: Tr.t("widgets.graphMiddle"),
                            far: Tr.t("widgets.graphFar"),
                            front: Tr.t("widgets.graphFront")
                        })[Config.loadLayer] ?? Tr.t("widgets.graph")
                    on: Config.loadLayer !== "off"
                    onUsed: root.turnGraph()
                }
                WidgetSlice {
                    width: kinds.part
                    letters: root.letters
                    key: "e"
                    icon: "cloud-snow"
                    words: Tr.t("widgets.scene")
                    on: root.scene || Stage.now.effect !== "off"
                    onUsed: root.openScene()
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
            property real out: root.shown && root.ready && (root.scene || Widgets.selected.length > 0) ? 1 : 0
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
                words: root.scene ? Tr.t("widgets.wallpaper") : root.deep ? Tr.t("widgets.clock") : root.many ? Tr.t("widgets.many", {
                    n: Widgets.selected.length
                }) : Widgets.kinds.find(k => k[0] === Widgets.find(Widgets.selected[0])?.item)?.[1] ?? ""
                strong: true
                told: true
                past: root.past
            }
            Row {
                id: options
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
                        readonly property int now: Widgets.layers.indexOf(Widgets.layerOf(root.layered))
                        width: implicitWidth
                        letters: root.letters
                        key: index === (now + 1) % Widgets.layers.length ? "b" : ""
                        words: ({
                                auto: Tr.t("widgets.auto"),
                                seek: Tr.t("widgets.seek"),
                                subject: Tr.t("widgets.behind"),
                                near: Tr.t("widgets.near"),
                                middle: Tr.t("widgets.middle"),
                                far: Tr.t("widgets.far")
                            })[modelData] ?? Tr.t("widgets.front")
                        on: index === now
                        onUsed: Widgets.setLayer(root.layered.id, modelData)
                    }
                }
                // The living wallpaper: what moves, how much, where, and what the pointer does.
                WidgetStep {
                    visible: root.scene
                    width: implicitWidth
                    letters: root.letters
                    strong: true
                    value: Tr.t("wallpaper.moves." + Stage.now.effect)
                    less: "["
                    greater: "]"
                    onStepped: by => root.deeds[by > 0 ? "]" : "["]()
                }
                WidgetStep {
                    visible: root.scene && Stage.now.effect !== "off"
                    width: implicitWidth
                    letters: root.letters
                    words: Tr.t("widgets.amount")
                    value: Math.round(100 * Stage.now.amount) + " %"
                    less: "-"
                    greater: "+"
                    onStepped: by => root.addAmount(by)
                }
                WidgetSlice {
                    visible: root.scene && Stage.now.effect !== "off"
                    width: implicitWidth
                    letters: root.letters
                    key: "b"
                    icon: "layers"
                    words: Tr.t("effect.depth." + Stage.now.layer)
                    onUsed: root.deeds["b"]()
                }
                WidgetSlice {
                    // Smoke is nothing but that.
                    visible: root.scene && !["off", "smoke"].includes(Stage.now.effect)
                    width: implicitWidth
                    letters: root.letters
                    key: "p"
                    words: Tr.t("widgets.pointer")
                    on: Config.effectPointer
                    onUsed: root.deeds["p"]()
                }
                WidgetSlice {
                    visible: root.scene && Stage.now.effect !== "off" && Widgets.screens.length > 1
                    width: implicitWidth
                    letters: root.letters
                    key: "t"
                    icon: "monitor"
                    words: Tr.t("screens." + Config.effectScreens)
                    onUsed: root.deeds["t"]()
                }
                WidgetSlice {
                    visible: root.scene
                    width: implicitWidth
                    letters: root.letters
                    key: "0"
                    icon: "image"
                    words: Tr.t("widgets.alone")
                    on: Stage.alone
                    onUsed: root.deeds["0"]()
                }
                WidgetStep {
                    visible: root.scene
                    width: implicitWidth
                    letters: root.letters
                    words: Tr.t("widgets.lean")
                    value: Config.parallax + " px"
                    less: ","
                    greater: "."
                    onStepped: by => root.deeds[by > 0 ? "." : ","]()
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
                x: options.x + options.width
                width: gone.x - x
                letters: root.letters
                told: true
                Label {
                    height: root.tall
                    width: Math.min(implicitWidth, Math.max(0, gone.x - options.x - options.width - 48))
                    text: root.scene ? "" : root.deep && !DeepClock.on ? DeepClock.why : Tr.t("widgets.how")
                    font.pixelSize: root.letters
                    color: Colors.glassDim
                }
            }
            WidgetSlice {
                id: gone
                // The clock has "off".
                visible: !root.deep && !root.scene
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
