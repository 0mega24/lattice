pragma ComponentBehavior: Bound
import QtQuick
import qs.config
import qs.theme
import qs.services
import qs.components

// Arranging the desktop widgets: drag them, or select with tab and move with the arrows. The lines
// below the bar have the screens, what can be added, and where the big clock and the graph lie.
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
    // The big clock is on this screen, or could be.
    readonly property bool big: DeepClock.wanted && DeepClock.screen.name === screen.name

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
        else if (k === Qt.Key_G && screen.name === DeepClock.screen?.name)
            Config.loadLayer = ({
                    off: "behind",
                    behind: "front",
                    front: "off"
                })[Config.loadLayer];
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

    // Out of the bar, and behind it on the way.
    Item {
        y: Theme.barHeight + Theme.barInset
        width: parent.width
        height: 2 * lines.tall + lines.spacing
        clip: root.out < 1
        // No click between the pieces goes to the widgets.
        MouseArea {
            anchors.fill: parent
        }
        Column {
            id: lines
            readonly property real tall: Math.round(Config.launcherHeight * Config.textScale)
            y: (root.out - 1) * parent.height
            spacing: Config.pieceGap
            opacity: Math.min(1, 2 * root.out)
            Item {
                width: root.width
                height: lines.tall
                Row {
                    id: kinds
                    x: -root.past
                    height: parent.height
                    Item {
                        width: root.past + title.implicitWidth + 44 + (map.visible ? map.width + 20 : 0)
                        height: parent.height
                        Piece {
                            width: parent.width - Config.pieceGap / 2
                            height: parent.height
                            before: Theme.tanChosen
                            color: Colors.glass
                        }
                        Label {
                            id: title
                            x: root.past + 20
                            height: parent.height
                            text: Tr.t("widgets.title")
                            weight: Font.Bold
                            font.pixelSize: root.letters
                            color: Colors.glassInk
                        }
                        // The screens as they stand.
                        Item {
                            id: map
                            readonly property var all: Widgets.screens
                            readonly property real west: Math.min(...all.map(s => s.x))
                            readonly property real north: Math.min(...all.map(s => s.y))
                            readonly property real unit: (lines.tall - 14) / Math.max(1, ...all.map(s => s.y + s.height - north))
                            x: title.x + title.width + 20
                            y: 7
                            visible: all.length > 1
                            width: Math.max(...all.map(s => s.x + s.width - west)) * unit
                            height: lines.tall - 14
                            Repeater {
                                model: map.all
                                Rectangle {
                                    id: tile
                                    required property int index
                                    required property var modelData
                                    readonly property bool here: modelData.name === root.screen.name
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
                    Repeater {
                        model: Widgets.kinds
                        WidgetSlice {
                            required property var modelData
                            letters: root.letters
                            key: modelData[2]
                            words: modelData[1]
                            on: Widgets.has(modelData[0], root.screen)
                            onUsed: Widgets.toggle(modelData[0], root.screen)
                        }
                    }
                }
                WidgetHints {
                    x: kinds.x + kinds.width
                    width: root.width + root.past - x
                    height: parent.height
                    past: root.past
                    letters: root.letters
                    keys: [["tab", Tr.t("key.next"), () => Widgets.next(1, root.screen)], ["x", Tr.t("key.remove"), () => Widgets.remove()], ["esc", Tr.t("key.done"), () => ShellState.close()]]
                }
            }
            Item {
                width: root.width
                height: lines.tall
                Row {
                    id: layers
                    x: -root.past
                    height: parent.height
                    WidgetLayer {
                        visible: root.big
                        past: root.past
                        letters: root.letters
                        words: Tr.t("widgets.clock")
                        key: "b"
                        choices: [["auto", Tr.t("widgets.behind")], ["front", Tr.t("widgets.front")], ["off", Tr.t("widgets.off")]]
                        current: DeepClock.layer
                        onPicked: name => DeepClock.set({
                                layer: name
                            })
                    }
                    WidgetLayer {
                        visible: root.screen.name === DeepClock.screen?.name
                        past: root.big ? 0 : root.past
                        letters: root.letters
                        words: Tr.t("widgets.graph")
                        key: "g"
                        choices: [["behind", Tr.t("widgets.behind")], ["front", Tr.t("widgets.front")], ["off", Tr.t("widgets.off")]]
                        current: Config.loadLayer
                        onPicked: name => Config.loadLayer = name
                    }
                }
                WidgetHints {
                    readonly property bool alone: layers.width === 0
                    x: layers.x + layers.width
                    width: root.width + root.past - x
                    height: parent.height
                    past: root.past
                    before: alone ? root.past : 0
                    letters: root.letters
                    note: root.big && DeepClock.why || (layers.width > 0 && Config.loadLayer === "behind" && !DeepClock.hasMap ? Tr.t("clock.noSubject") : "")
                    keys: [["h j k l", Tr.t("key.move")], ["shift", Tr.t("key.further")]].concat(Widgets.screens.length > 1 ? [["1-" + Widgets.screens.length, Tr.t("key.screen")]] : []).concat(root.big ? [["+ −", Tr.t("key.clockSize")], ["[ ]", Tr.t("key.outline")], ["0", Tr.t("key.clockReset"), () => DeepClock.reset()]] : [])
                }
            }
        }
    }
}
