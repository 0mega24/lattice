import QtQuick
import qs.theme

// What the open piece of the island says in one of its states. The old words go before the new ones come.
Item {
    id: root
    property bool on: false
    anchors.fill: parent
    visible: opacity > 0
    // Gone at the half of it, there from the half on: never two of them over each other.
    property real shown: on ? 1 : 0
    opacity: Math.max(0, 2 * shown - 1)
    Behavior on shown {
        NumberAnimation {
            duration: 2 * Motion.fast2
        }
    }
}
