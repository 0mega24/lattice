pragma Singleton
import QtQuick
import Quickshell
import qs.config

// Quick off the mark, then a long soft stop. The same curves are in Shale's
// ~/.config/shale/motion.lua, so windows and the shell move alike.
Singleton {
    readonly property bool reduced: Config.reduceMotion
    function at(ms) {
        return Math.round(ms / Config.motionSpeed);
    }

    // Ground and words, 90 to 180; what closes, 180; things that move, 280; what opens, 380: it looks finished long before that.
    readonly property int fast1: reduced ? 0 : at(90)
    readonly property int fast2: reduced ? 70 : at(130)
    readonly property int moderate1: reduced ? 70 : at(180)
    readonly property int moderate2: reduced ? 70 : at(280)
    readonly property int slow1: reduced ? 70 : at(380)
    readonly property int slow2: reduced ? 70 : at(500)

    // Bezier control points as QML's bezierCurve wants them (ending in 1, 1).
    readonly property var standard: [0.16, 1, 0.3, 1, 1, 1]
    readonly property var exit: [0.4, 0, 0.9, 0.6, 1, 1]
    // Goes 3 % past its end: only for the place or the scale of what stands free, never for opacity, color or what touches an edge.
    readonly property var expressive: reduced ? standard : [0.2, 1.3, 0.35, 1, 1, 1]
}
