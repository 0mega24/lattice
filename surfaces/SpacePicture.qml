pragma ComponentBehavior: Bound
import QtQuick
import qs.config
import qs.theme
import qs.services
import qs.components

// The picture of a workspace, drawn from the wallpaper and its windows at their places, so it is right for a hidden one too. It is
// wider than the screen by `margin` at each side: a piece that leans shows wallpaper beside the first and the last window.
Item {
    id: root
    // The screen, or what a window that is the whole picture takes.
    property size box
    property real k: 1
    property real margin: 0
    property var windows: []
    // The wallpaper of the display (Overview.qml) as it is and blurred, each a texture with the shape of this picture.
    property Item wall
    property Item soft
    width: box.width * k + 2 * margin
    height: box.height * k
    visible: false
    layer.enabled: true
    ShaderEffect {
        id: ground
        readonly property real cover: Math.max(root.width / Math.max(1, root.wall.width), root.height / Math.max(1, root.wall.height))
        property Item source: root.wall
        anchors.centerIn: parent
        width: root.wall.width * cover
        height: root.wall.height * cover
    }
    Repeater {
        model: root.windows
        ShaderEffect {
            id: window
            required property var modelData
            x: root.margin + modelData.x * root.k
            y: modelData.y * root.k
            width: modelData.w * root.k
            height: modelData.h * root.k
            property Item source: shot
            property Item soft: root.soft
            property vector2d body: Qt.vector2d(width, height)
            property vector4d part: Qt.vector4d((x - ground.x) / ground.width, (y - ground.y) / ground.height, width / ground.width, height / ground.height)
            property color fill: Colors.raised
            property real there: shot.status === Image.Ready || shot.implicitWidth > 0 ? 1 : 0
            property real radius: Theme.radiusPanel * root.k
            property real through: 0.3
            Behavior on there {
                NumberAnimation {
                    duration: Motion.moderate1
                }
            }
            fragmentShader: Qt.resolvedUrl("../components/shaders/window.frag.qsb")
            Image {
                id: shot
                visible: false
                asynchronous: true
                cache: false
                retainWhileLoading: true
                // Fixed for a window: another size would read it again.
                sourceSize.width: Math.round(window.modelData.w * root.k)
                source: Spaces.shots[window.modelData.id] ?? ""
            }
            AppIcon {
                anchors.centerIn: parent
                opacity: 1 - window.there
                size: Math.min(64, parent.width / 3, parent.height / 3)
                source: window.modelData.icon
            }
        }
    }
}
