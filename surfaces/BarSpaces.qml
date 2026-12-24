pragma ComponentBehavior: Bound
import QtQuick
import Quickshell
import qs.config
import qs.theme
import qs.components

// The workspaces of one display, one block of the bar (or a slice each, Config.barBlocks), with nothing but their names: faint while it is empty, bright with a window in
// it, on the chosen ground while it shows. It knows nothing of the compositor: Bar.qml gives it what there is. The overview (SpaceBand.qml) grows out of these.
Item {
    id: root
    // [{name, active, use}], `use` is "urgent", "used" or "free".
    property var spaces: []
    property bool band: false
    // As a BarPiece, for the first and the last one.
    property bool opens: false
    property bool atLeft: false
    property bool closes: false
    property bool shown: spaces.length > 0
    property real room: 2000
    property bool block: true
    signal picked(int index)
    signal stepped(int by)
    readonly property int active: spaces.findIndex(s => s.active)
    readonly property real gap: block ? 0 : Theme.barInset
    // They get narrower where there are many.
    readonly property real fold: Math.max(20, Math.min(Theme.barGroup + 2, (room + gap) / Math.max(1, spaces.length) - gap))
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
    // itemAt tells nobody when a slice is made: this does.
    property int made: 0
    readonly property var goals: made >= 0 ? spaces.map((_, i) => Math.max(fold, slices.itemAt(i)?.least ?? 0)) : []
    implicitHeight: Theme.barGroup
    implicitWidth: goals.reduce((a, w) => a + w + gap, -gap)
    BarPiece {
        anchors.fill: parent
        visible: root.block
        band: root.band
        opens: root.opens
        atLeft: root.atLeft
        closes: root.closes
    }
    Repeater {
        id: slices
        onItemAdded: root.made++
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
            readonly property real least: number.implicitWidth + 14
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
            inside: root.block
            opens: root.opens && index === 0
            atLeft: root.atLeft && index === 0
            closes: root.closes && index === root.spaces.length - 1
            chosen: current
            over: hand.containsMouse
            fill: urgent ? Colors.blend(ground, Colors.red, 0.28) : ground
            Label {
                id: number
                anchors.centerIn: parent
                text: slice.modelData
                weight: Font.Bold
                font.pixelSize: Theme.textBar
                color: slice.urgent ? Colors.red : slice.current || slice.space.use === "used" ? Colors.glassInk : Colors.faint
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
