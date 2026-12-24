import QtQuick
import qs.theme

// A piece that opens or folds, and those beside it: they start softly and come to rest softly.
NumberAnimation {
    duration: Motion.slow1
    easing.type: Easing.BezierSpline
    easing.bezierCurve: Motion.expressive
}
