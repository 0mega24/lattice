import QtQuick
import qs.theme

// Goes after `goal` without a stop when the goal moves on: fast when far, soft at the end. For what follows a
// wheel, a finger or a held key, where an animation would start again at each step.
FrameAnimation {
    id: root
    property real goal: 0
    property real value: 0
    // Off: there at once.
    property bool slide: true
    // Nearer than this is there.
    property real near: 0.001
    running: slide && value !== goal
    onGoalChanged: if (!slide)
        value = goal
    onSlideChanged: if (!slide)
        value = goal
    onTriggered: {
        const left = (goal - value) * Math.exp(-Math.min(frameTime, 0.05) * 1000 * 4 / Motion.moderate2);
        value = Math.abs(left) < near ? goal : goal - left;
    }
}
