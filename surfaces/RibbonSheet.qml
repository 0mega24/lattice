import QtQuick
import qs.config
import qs.components

// A piece of glass with rows in it; what does not fit scrolls, with a slim bar.
// It stops at whole rows, so its edge never cuts one.
Item {
    id: root
    property var panel
    default property alias rows: list.data
    readonly property real natural: list.implicitHeight + 16
    readonly property real step: (panel.rowTall ?? 34) + list.spacing
    // The largest height up to `h` that shows whole rows.
    function whole(h) {
        return Math.max(1, Math.floor((h - 16 + list.spacing) / step)) * step - list.spacing + 16;
    }
    Piece {
        anchors.fill: parent
        before: root.panel.side
        color: root.panel.glass
    }
    Flickable {
        id: view
        anchors.fill: parent
        anchors.margins: 8
        contentHeight: list.implicitHeight
        interactive: contentHeight > height + 1
        clip: interactive
        boundsBehavior: Flickable.StopAtBounds
        onMovementEnded: contentY = Math.max(0, Math.min(contentHeight - height, Math.round(contentY / root.step) * root.step))
        Behavior on contentY {
            enabled: !view.moving
            Glide {}
        }
        Column {
            id: list
            width: parent.width - (view.interactive ? 6 : 0)
            spacing: 2
        }
    }
    Steps {
        column: list
        slant: root.panel.side
        middle: view.contentY + view.height / 2
    }
    Rail {
        x: root.width - 11
        y: 8
        height: root.height - 16
        visible: view.interactive
        slant: root.panel.side
        share: view.height / Math.max(1, view.contentHeight)
        at: view.contentY / Math.max(1, view.contentHeight - view.height)
        onAsked: at => view.contentY = at * (view.contentHeight - view.height)
    }
}
