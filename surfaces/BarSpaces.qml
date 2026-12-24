import QtQuick
import qs.config
import qs.theme
import qs.components

// The workspaces of one display on one slice of the bar. It knows nothing of the compositor: Bar.qml gives it what there is.
BarPiece {
    id: root
    // [{name, active, use}], `use` is "urgent", "used" or "free".
    property var spaces: []
    // The Artix mark is its first cell.
    property bool marked: false
    signal picked(int index)
    signal stepped(int by)
    signal launched
    readonly property int active: spaces.findIndex(s => s.active)
    // Room for the joined Artix mark.
    readonly property int lead0: root.marked ? 32 : 0
    readonly property int pad: 3
    implicitWidth: lead0 + cells.width + 2 * pad
    // The ground of the active one stretches to the next and then draws in: its leading edge moves first.
    readonly property Item now: active >= 0 && all.count > active ? all.itemAt(active) : null
    readonly property real target: now ? now.x + now.width / 2 : 0
    property real wide: now?.width ?? 0
    property real lead: target
    property real trail: target
    Behavior on lead {
        NumberAnimation {
            duration: Motion.fast2
            easing.type: Easing.BezierSpline
            easing.bezierCurve: Motion.standard
        }
    }
    Behavior on trail {
        Glide {}
    }
    Behavior on wide {
        Glide {}
    }
    Piece {
        visible: root.now !== null
        x: root.pad + root.lead0 + Math.min(root.lead, root.trail) - root.wide / 2 + 1
        y: 3
        width: Math.abs(root.lead - root.trail) + root.wide - 2
        height: parent.height - 6
        before: Theme.tanChosen
        radius: Theme.inner(Theme.radiusBar, 3)
        color: Colors.glassChosen
    }
    Item {
        visible: root.marked
        width: root.lead0
        height: parent.height
        ArtixMark {
            x: 11
            anchors.verticalCenter: parent.verticalCenter
            size: 16
            color: Colors.glassBright
        }
        MouseArea {
            anchors.fill: parent
            cursorShape: Qt.PointingHandCursor
            onClicked: root.launched()
        }
    }
    Row {
        id: cells
        x: root.pad + root.lead0
        height: parent.height
        Repeater {
            id: all
            model: root.spaces.length
            Item {
                id: cellItem
                readonly property var space: root.spaces[index] ?? ({})
                required property int index
                readonly property bool isActive: index === root.active
                // A name gets the room it needs.
                width: Math.max(root.height - 4, name.implicitWidth + 18)
                height: parent.height
                Label {
                    id: name
                    anchors.centerIn: parent
                    text: cellItem.space.name ?? ""
                    font.pixelSize: Theme.textBar
                    weight: cellItem.isActive ? 600 : Font.Normal
                    color: cellItem.isActive ? Colors.glassInk : cellItem.space.use === "urgent" ? Colors.red : cellItem.space.use === "used" ? Colors.glassDim : Colors.faint
                }
                MouseArea {
                    anchors.fill: parent
                    cursorShape: Qt.PointingHandCursor
                    onClicked: root.picked(cellItem.index)
                }
            }
        }
    }
    WheelHandler {
        onWheel: e => root.stepped(e.angleDelta.y > 0 ? -1 : 1)
    }
}
