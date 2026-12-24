pragma ComponentBehavior: Bound
import QtQuick
import Quickshell
import qs.config
import qs.theme
import qs.components

// The workspaces of one display, a slice of the bar each: the current one is wide and says what is in it, the others have only their
// name. It knows nothing of the compositor: Bar.qml gives it what there is. The overview (SpaceBand.qml) grows out of these.
Item {
    id: root
    // [{name, active, use, icons, title}], `use` is "urgent", "used" or "free".
    property var spaces: []
    property bool band: false
    // As a BarPiece, for the first and the last one.
    property bool opens: false
    property bool atLeft: false
    property bool closes: false
    property bool shown: spaces.length > 0
    // The room there is, and the most of it that a title takes.
    property real room: 2000
    property real most: 400
    signal picked(int index)
    signal stepped(int by)
    readonly property int active: spaces.findIndex(s => s.active)
    readonly property real gap: Theme.barInset
    // Folded ones get narrower where there are many.
    readonly property real fold: Math.max(20, Math.min(Theme.barGroup + 2, (room - 120) / Math.max(1, spaces.length - 1) - gap))
    // Where each stands: {x, w} by name.
    readonly property var places: {
        const found = {};
        for (let i = 0; i < slices.count; i++) {
            const s = slices.itemAt(i);
            if (s)
                found[s.modelData] = {
                    x: s.x,
                    w: s.width
                };
        }
        return found;
    }
    readonly property var goals: {
        const widths = [];
        let folded = 0;
        for (let i = 0; i < spaces.length; i++) {
            const w = Math.max(fold, slices.itemAt(i)?.least ?? 0);
            widths.push(w);
            folded += i === active ? 0 : w + gap;
        }
        if (active >= 0)
            widths[active] = Math.max(widths[active], Math.min(slices.itemAt(active)?.wanted ?? 0, room - folded));
        return widths;
    }
    implicitHeight: Theme.barGroup
    implicitWidth: goals.reduce((a, w) => a + w + gap, -gap)
    Repeater {
        id: slices
        model: ScriptModel {
            values: root.spaces.map(s => s.name)
        }
        BarPiece {
            id: slice
            required property string modelData
            required property int index
            readonly property var space: root.spaces[index] ?? ({})
            readonly property bool current: index === root.active
            readonly property bool urgent: space.use === "urgent" && !current
            // A name gets the room it needs.
            readonly property real least: words.head + (root.fold < 30 ? 7 : words.pad)
            readonly property real wanted: words.head + words.strip + (words.title ? Math.min(root.most, words.wanted - words.head - words.strip) : words.pad)
            x: root.goals.slice(0, index).reduce((a, w) => a + w + root.gap, 0)
            width: root.goals[index] ?? 0
            Behavior on x {
                enabled: root.ready
                Unfold {}
            }
            Behavior on width {
                enabled: root.ready
                Unfold {}
            }
            band: root.band
            opens: root.opens && index === 0
            atLeft: root.atLeft && index === 0
            closes: root.closes && index === root.spaces.length - 1
            chosen: current
            over: hand.containsMouse
            fill: urgent ? Colors.blend(ground, Colors.red, 0.28) : ground
            SpaceWords {
                id: words
                anchors.fill: parent
                name: slice.modelData
                pad: root.fold < 30 ? 7 : 12
                ink: slice.current ? Colors.glassInk : slice.urgent ? Colors.red : slice.space.use === "used" ? Colors.glassInk : Colors.faint
                // Those of a folded one have no room; while it folds they go one by one.
                icons: slice.space.icons ?? []
                title: slice.space.title ?? ""
            }
            MouseArea {
                id: hand
                anchors.fill: parent
                hoverEnabled: true
                cursorShape: Qt.PointingHandCursor
                onClicked: root.picked(slice.index)
            }
        }
    }
    // Not while the first ones come.
    property bool ready: false
    Timer {
        running: root.spaces.length > 0
        interval: 100
        onTriggered: root.ready = true
    }
    WheelHandler {
        onWheel: e => root.stepped(e.angleDelta.y > 0 ? -1 : 1)
    }
}
