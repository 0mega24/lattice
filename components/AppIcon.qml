import QtQuick
import qs.config
import qs.theme

// An app icon (a themed or file icon). With Config.iconDuotone it is drawn in
// two tones of the wallpaper colours (shaders/twotone.frag), which keeps Config.iconColour of its own, else as it is. An app
// without an icon in the theme has a line icon.
Item {
    id: root
    property string source: ""
    property real size: 20
    // Of the line icon.
    property color line: Colors.glassBright
    // One tone stays near the surface and one far from it. Dark parts of the
    // icon take the darker tone in both modes, so the icon is never a negative.
    readonly property color near: Colors.mix(Colors.layer1, Colors.accent, 0.4)
    readonly property color far: Colors.mix(Colors.accent, Colors.ink, 0.5)
    implicitWidth: size
    implicitHeight: size
    Icon {
        anchors.centerIn: parent
        visible: root.source === ""
        name: "app-window"
        size: root.size * 0.82
        color: root.line
    }
    Image {
        id: plain
        anchors.fill: parent
        visible: !Config.iconDuotone
        source: root.source
        sourceSize: Qt.size(root.size * 2, root.size * 2)
    }
    ShaderEffect {
        anchors.fill: parent
        visible: Config.iconDuotone && plain.status === Image.Ready
        property Item source: plain
        property real keep: Config.iconColour
        property color low: Colors.light ? root.far : root.near
        property color high: Colors.light ? root.near : root.far
        fragmentShader: Qt.resolvedUrl("shaders/twotone.frag.qsb")
    }
}
