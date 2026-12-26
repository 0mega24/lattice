import QtQuick
import qs.theme

// Moves at once and comes to rest softly: for what follows a key.
NumberAnimation {
    duration: Motion.moderate2
    easing.type: Easing.BezierSpline
    easing.bezierCurve: Motion.standard
}
