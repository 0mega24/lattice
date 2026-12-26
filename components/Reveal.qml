import QtQuick
import qs.theme

// What comes out of an edge or a corner and goes back: it takes its time to come to rest, and is gone at once.
Anim {
    property bool open: false
    duration: open ? Motion.slow1 : Motion.moderate1
    easing.bezierCurve: open ? Motion.standard : Motion.exit
}
