import QtQuick
import qs.theme
import qs.services
import qs.components

// A box of Shale's open Overview (a card, the room for a name) on its monitor. It moves as Shale moves its cards:
// in the time that it gives, with its curve 3t² - 2t³.
Item {
    id: root
    // In the pixels of the whole layout, as `origin`: the corner of the window that this is in.
    property var box: null
    required property point origin
    // The part on this monitor: Shale puts what does not fit past the edge.
    readonly property rect seen: {
        const left = Math.max(0, -x), top = Math.max(0, -y);
        return Qt.rect(left, top, Math.max(0, Math.min(width, parent.width - x) - left), Math.max(0, Math.min(height, parent.height - y) - top));
    }
    x: (box?.x ?? 0) - origin.x
    y: (box?.y ?? 0) - origin.y
    width: box?.width ?? 0
    height: box?.height ?? 0
    Behavior on x {
        Move {}
    }
    Behavior on y {
        Move {}
    }
    Behavior on width {
        Move {}
    }
    Behavior on height {
        Move {}
    }
    // A new card comes from its window, so its text waits until it rests.
    opacity: 0
    SequentialAnimation on opacity {
        PauseAnimation {
            duration: Shale.overview?.card_move_ms ?? 0
        }
        Anim {
            to: 1
            duration: Motion.moderate1
        }
    }

    component Move: NumberAnimation {
        duration: Shale.overview?.card_move_ms ?? 0
        easing.type: Easing.BezierSpline
        easing.bezierCurve: [1 / 3, 0, 2 / 3, 1, 1, 1]
    }
}
