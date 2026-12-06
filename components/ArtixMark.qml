import QtQuick
import QtQuick.Shapes
import qs.theme

// Monochrome silhouette from Artix's installed artixlinux-logo.svg artwork.
Item {
    id: root
    property real size: 20
    property color color: Colors.accent
    implicitWidth: size
    implicitHeight: size
    Shape {
        preferredRendererType: Shape.CurveRenderer
        scale: root.size / 256
        transformOrigin: Item.TopLeft
        ShapePath {
            fillColor: root.color
            strokeWidth: -1
            PathSvg {
                path: "m128 0-44.023 90.258 121.15 67.879zm-57.32 117.53-67.535 138.47 200.4-82.793zm147.69 67.758-63.207 36.285 97.695 34.43z"
            }
        }
    }
}
