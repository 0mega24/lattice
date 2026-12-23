import QtQuick
import qs.components

// Room for the open list between two rows: it opens and closes in a glide.
Item {
    id: root
    property bool on
    property real full
    property real grown: on ? 1 : 0
    Behavior on grown {
        Glide {}
    }
    height: full * grown
    visible: grown > 0
}
