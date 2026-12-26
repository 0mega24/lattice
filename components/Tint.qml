import QtQuick
import qs.theme

// A color that changes: under the pointer, or when something is chosen.
ColorAnimation {
    duration: Motion.moderate1
    easing.type: Easing.BezierSpline
    easing.bezierCurve: Motion.standard
}
