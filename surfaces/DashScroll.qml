import QtQuick
import qs.theme
import qs.components

// A list in an open piece; it scrolls when there is more than the piece has room for.
Flickable {
    id: root
    default property alias rows: list.data
    property alias spacing: list.spacing
    // The height of its rows, where they are all the same: then it is as high as whole ones, and none is cut.
    property real row: 0
    contentHeight: list.height
    interactive: contentHeight > height + 1
    clip: interactive
    boundsBehavior: Flickable.StopAtBounds
    // Whether there was something left to scroll to.
    function step(d) {
        const to = Math.max(0, Math.min(contentHeight - height, contentY + d * (row > 0 ? 2 * row : 80)));
        if (!interactive || Math.abs(to - contentY) < 1)
            return false;
        contentY = to;
        return true;
    }
    Behavior on contentY {
        enabled: !root.moving
        Glide {}
    }
    Column {
        id: list
        width: root.width - (root.interactive ? 14 : 0)
    }
    // Where it is, when there is more.
    Rectangle {
        visible: root.interactive
        parent: root
        x: root.width - width
        y: root.visibleArea.yPosition * root.height
        width: 3
        height: Math.max(20, root.visibleArea.heightRatio * root.height)
        radius: 1.5
        color: Colors.alpha(Colors.glassInk, root.moving ? 0.5 : 0.28)
    }
}
