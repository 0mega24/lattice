import QtQuick
import qs.theme
import qs.services

// The empty desktop under the pointer: a drag draws a box. While the widgets are being edited it
// selects those it touches, and a drag that starts on one moves the selected ones.
MouseArea {
    id: root
    required property var screen
    property point from
    property bool boxed: false
    property bool moving: false
    readonly property rect box: Qt.rect(Math.min(from.x, mouseX), Math.min(from.y, mouseY), Math.abs(mouseX - from.x), Math.abs(mouseY - from.y))

    hoverEnabled: Widgets.editing
    cursorShape: moving ? Qt.ClosedHandCursor : Widgets.editing && Widgets.hit(screen, mouseX, mouseY) ? Qt.OpenHandCursor : Qt.ArrowCursor
    onPressed: m => {
        from = Qt.point(m.x, m.y);
        const id = Widgets.editing ? Widgets.hit(screen, m.x, m.y) : "";
        moving = id !== "";
        if (!moving)
            Widgets.selected = [];
        else if (!Widgets.selected.includes(id))
            Widgets.selected = m.modifiers & Qt.ShiftModifier ? Widgets.selected.concat(id) : [id];
    }
    onPositionChanged: m => {
        if (!pressed)
            return;
        if (moving) {
            Widgets.drag = Qt.point(m.x - from.x, m.y - from.y);
            return;
        }
        // A few pixels are a click.
        boxed = boxed || Math.abs(m.x - from.x) + Math.abs(m.y - from.y) > 6;
        if (boxed && Widgets.editing)
            Widgets.selected = Widgets.within(screen, box);
    }
    onReleased: end()
    onCanceled: end()
    function end() {
        if (moving)
            Widgets.drop();
        moving = boxed = false;
    }
    Rectangle {
        visible: root.boxed
        x: root.box.x
        y: root.box.y
        width: root.box.width
        height: root.box.height
        radius: Theme.radiusChip
        color: Colors.alpha(Colors.accent, 0.16)
        border.width: 1
        border.color: Colors.accent
    }
}
