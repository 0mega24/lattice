import QtQuick
import qs.config
import qs.components

// A piece of glass with rows in it; what does not fit scrolls, with a slim bar.
Item {
    id: root
    property var panel
    default property alias rows: list.data
    readonly property real natural: list.implicitHeight + 16
    Piece {
        anchors.fill: parent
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
        Column {
            id: list
            width: parent.width - (view.interactive ? 6 : 0)
            spacing: 2
        }
    }
    Rail {
        x: root.width - 11
        y: 8
        height: root.height - 16
        visible: view.interactive
        slant: 0
        share: view.height / Math.max(1, view.contentHeight)
        at: view.contentY / Math.max(1, view.contentHeight - view.height)
        onAsked: at => view.contentY = at * (view.contentHeight - view.height)
    }
}
