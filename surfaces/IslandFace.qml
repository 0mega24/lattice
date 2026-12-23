import QtQuick
import qs.theme

// What the open piece of the island says in one of its states. The old words go before the new ones come.
Item {
    id: root
    property bool on: false
    anchors.fill: parent
    visible: opacity > 0
    opacity: on ? 1 : 0
    Behavior on opacity {
        SequentialAnimation {
            PauseAnimation {
                duration: root.on ? Motion.fast2 : 0
            }
            NumberAnimation {
                duration: Motion.fast2
            }
        }
    }
}
