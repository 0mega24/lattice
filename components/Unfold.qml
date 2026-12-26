import QtQuick
import qs.theme

// A piece that opens or folds, and those beside it: they start at once and come to rest softly, never past the end, which would open a gap at the edge of the screen.
NumberAnimation {
    duration: Motion.slow1
    easing.type: Easing.BezierSpline
    easing.bezierCurve: Motion.standard
}
