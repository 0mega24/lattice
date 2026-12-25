import QtQuick
import qs.config
import qs.services

// The empty desktop under the pointer: a drag draws a box, over all displays (widgets/SelectBox.qml). While the widgets are being edited it
// selects those it touches, and a drag that starts on one moves the selected ones.
MouseArea {
    id: root
    required property var screen
    property point from
    property bool boxed: false
    property bool moving: false

    hoverEnabled: Widgets.editing
    cursorShape: moving ? Qt.ClosedHandCursor : Widgets.editing && Widgets.under ? Qt.OpenHandCursor : Qt.ArrowCursor
    readonly property string at: Widgets.editing && containsMouse ? Widgets.hit(screen, mouseX, mouseY) : ""
    onAtChanged: Widgets.under = at
    // A click on nothing with nothing chosen ends the editing.
    property bool idle: false
    onPressed: m => {
        idle = Widgets.selected.length === 0;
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
        if (!boxed || !screen)
            return;
        Widgets.box = Qt.rect(screen.x + Math.min(from.x, m.x), screen.y + Math.min(from.y, m.y), Math.abs(m.x - from.x), Math.abs(m.y - from.y));
        Widgets.boxed = true;
        if (Widgets.editing)
            Widgets.selected = Widgets.within(Widgets.box);
    }
    onReleased: {
        if (Widgets.editing && idle && !moving && !boxed)
            ShellState.close();
        end();
    }
    onCanceled: end()
    Component.onDestruction: end()
    function end() {
        if (moving)
            Widgets.drop();
        if (boxed)
            Widgets.boxed = false;
        moving = boxed = false;
    }
}
