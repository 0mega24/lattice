import QtQuick
import qs.components

// A list in an open piece; it scrolls when there is more than the piece has room for.
Flickable {
    id: root
    default property alias rows: list.data
    property alias spacing: list.spacing
    contentHeight: list.height
    interactive: contentHeight > height + 1
    clip: interactive
    boundsBehavior: Flickable.StopAtBounds
    // Whether there was something left to scroll to.
    function step(d) {
        const to = Math.max(0, Math.min(contentHeight - height, contentY + d * 80));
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
        width: root.width
    }
}
