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

    // Ground and words, 90 to 160; things that move, 220; what opens, 300; what closes is one step faster than it opened.
    readonly property int fast1: reduced ? 0 : at(90)
    readonly property int fast2: reduced ? 70 : at(130)
    readonly property int moderate1: reduced ? 70 : at(160)
    readonly property int moderate2: reduced ? 70 : at(220)
    readonly property int slow1: reduced ? 70 : at(300)
    readonly property int slow2: reduced ? 70 : at(500)

    // Bezier control points as QML's bezierCurve wants them (ending in 1, 1).
    readonly property var standard: [0.2, 0, 0.38, 0.9, 1, 1]
    readonly property var enter: [0, 0, 0.38, 0.9, 1, 1]
    readonly property var exit: [0.2, 0, 1, 0.9, 1, 1]
    readonly property var expressive: [0.4, 0.14, 0.3, 1, 1, 1]
}
