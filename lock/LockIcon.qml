import QtQuick
import QtQuick.Shapes
import "icons.js" as Icons

// The shell's Lucide line icon (see ../components/Icon.qml). icons.js links to the
// shell's set: the lock runs from this folder as its own root, without qs.theme,
// so only this small drawing part is a copy.
Item {
    id: root
    property string name
    property real size: 18
    property color color: LockTheme.foreground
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
