pragma Singleton
import QtQuick
import Quickshell
import qs.config

// Carbon motion tokens. The same curves drive Shale's window profile
// (~/.config/shale/motion.lua), so windows and the shell move alike.
Singleton {
    readonly property bool reduced: Config.reduceMotion
    function at(ms) {
        return Math.round(ms / Config.motionSpeed);
    }

    readonly property int fast1: reduced ? 0 : at(70)
    readonly property int fast2: reduced ? 70 : at(110)
    readonly property int moderate1: reduced ? 70 : at(150)
    readonly property int moderate2: reduced ? 70 : at(240)
    readonly property int slow1: reduced ? 70 : at(400)
    readonly property int slow2: reduced ? 70 : at(700)

    // Bezier control points as QML's bezierCurve wants them (ending in 1, 1).
    readonly property var standard: [0.2, 0, 0.38, 0.9, 1, 1]
    readonly property var enter: [0, 0, 0.38, 0.9, 1, 1]
    readonly property var exit: [0.2, 0, 1, 0.9, 1, 1]
    readonly property var expressive: [0.4, 0.14, 0.3, 1, 1, 1]

    // A list staggers this much per row, for at most staggerRows rows.
    readonly property int stagger: reduced ? 0 : at(15)
    readonly property int staggerRows: 8
}
