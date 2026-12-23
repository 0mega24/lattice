import QtQuick
import QtQuick.Shapes

// A flat piece whose left and right side each have their own slant (a tangent, as Theme.tan); 0 is upright.
// The middle line is where the item says.
Shape {
    id: root
    property real before: 0
    property real after: 0
    property color color
    preferredRendererType: Shape.CurveRenderer
    ShapePath {
        strokeWidth: -1
        fillColor: root.color
        startX: root.before * root.height / 2
        startY: 0
        PathLine {
            x: root.width + root.after * root.height / 2
            y: 0
        }
        PathLine {
            x: root.width - root.after * root.height / 2
            y: root.height
        }
        PathLine {
            x: -root.before * root.height / 2
            y: root.height
        }
    }
}
