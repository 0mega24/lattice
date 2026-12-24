import QtQuick
import qs.theme

// A picture in the shape of a Piece: clear, with a slanted cut on each side.
Item {
    id: root
    property alias source: picture.source
    property real before: 0
    property real after: before
    property real radius: Theme.radiusPiece
    property real radiusBefore: radius
    property real radiusAfter: radius
    readonly property bool there: picture.status === Image.Ready
    readonly property real wide: picture.implicitWidth
    readonly property real tall: picture.implicitHeight
    readonly property real shape: tall > 0 ? wide / tall : 0
    Image {
        id: picture
        visible: false
        asynchronous: true
        mipmap: true
        // Fixed: a size that follows the item would load it again on each step of a glide.
        sourceSize.width: 640
    }
    ShaderEffect {
        readonly property real lean: Math.ceil(Math.max(Math.abs(root.before), Math.abs(root.after)) * root.height / 2) + 1
        property vector2d full: Qt.vector2d(width, height)
        property vector2d body: Qt.vector2d(root.width, root.height)
        property real before: root.before
        property real after: root.after
        property real radius: root.radiusBefore
        property real radiusAfter: root.radiusAfter
        property real aspect: picture.implicitWidth / Math.max(1, picture.implicitHeight)
        property var source: picture
        x: -lean
        width: root.width + 2 * lean
        height: root.height
        visible: root.there && root.width > 1 && root.height > 1
        fragmentShader: Qt.resolvedUrl("shaders/sleeve.frag.qsb")
    }
}
