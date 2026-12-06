import QtQuick
import QtQuick.Shapes
import qs.theme
import "icons.js" as Icons

// A Lucide line icon. Unknown names draw nothing, so a typo shows up as a gap.
Item {
    id: root
    required property string name
    property real size: 16
    property color color: Colors.ink
    implicitWidth: size
    implicitHeight: size

    // Paths use Lucide's 24 px viewBox; the stroke scales with the icon.
    Shape {
        width: 24
        height: 24
        preferredRendererType: Shape.CurveRenderer
        transform: Scale {
            xScale: root.size / 24
            yScale: root.size / 24
        }
        ShapePath {
            fillColor: "transparent"
            strokeColor: root.color
            strokeWidth: 1.75
            capStyle: ShapePath.RoundCap
            joinStyle: ShapePath.RoundJoin
            PathSvg {
                path: Icons.path(root.name)
            }
        }
    }
}
