import QtQuick
import qs.config
import qs.theme

// A level: a round piece as far as the value, a bar that divides, and the rest as a piece of its own. Upright it fills from the foot
// and leans by `slant`; level it fills from the left.
Item {
    id: root

    property real value: 0
    property bool tall: false
    property real slant: 0
    property real radius: Theme.radiusChip
    property color color: Colors.glassChosen
    property color rest: Colors.alpha(Colors.glassInk, 0.14)
    property color mark: Colors.glassBright
    property real thick: 3
    // Between the bar and the two pieces.
    property real gap: 3
    // How much of the width the bar takes.
    property real part: 1
    readonly property real along: tall ? height : width
    readonly property real across: tall ? width : height
    readonly property real at: Math.max(0, Math.min(1, value))
    // The middle of the bar, from the foot or the left.
    readonly property real middle: thick / 2 + (along - thick) * at
    readonly property real filled: Math.max(0, middle - thick / 2 - gap)
    readonly property real free: Math.max(0, along - middle - thick / 2 - gap)

    function lean(from, length) {
        return tall ? (height / 2 - from - length / 2) * slant : 0;
    }

    Piece {
        visible: root.filled > 1
        x: root.lean(root.along - root.filled, root.filled)
        y: root.tall ? root.height - height : 0
        width: root.tall ? root.width : root.filled
        height: root.tall ? root.filled : root.height
        before: root.tall ? root.slant : 0
        radius: Math.min(root.radius, width / 2, height / 2)
        color: root.color
    }

    Piece {
        visible: root.free > 1
        x: root.tall ? root.lean(0, root.free) : root.width - width
        width: root.tall ? root.width : root.free
        height: root.tall ? root.free : root.height
        before: root.tall ? root.slant : 0
        radius: Math.min(root.radius, width / 2, height / 2)
        color: root.rest
    }

    Rectangle {
        width: root.tall ? Math.round(root.width * root.part) : root.thick
        height: root.tall ? root.thick : Math.round(root.height * root.part)
        x: root.tall ? (root.width - width) / 2 + root.lean(y, height) : root.middle - width / 2
        y: root.tall ? root.height - root.middle - height / 2 : (root.height - height) / 2
        radius: 1.5
        color: root.mark
    }

}
