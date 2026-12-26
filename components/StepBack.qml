import QtQuick
import qs.theme

// What stands on the wallpaper makes room for a surface at once, and is back only when that has gone.
SequentialAnimation {
    id: root
    property bool comes: false
    PauseAnimation {
        duration: root.comes ? Motion.moderate1 : 0
    }
    Anim {}
}
