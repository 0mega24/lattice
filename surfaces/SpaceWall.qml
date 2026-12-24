import QtQuick
import QtQuick.Effects
import qs.config
import qs.theme
import qs.services
import "../components/frame.js" as Frame

// The wallpaper of a display as a texture for the pictures of its workspaces (SpacePicture.qml), as wide as one of them, and the same
// blurred, as it shows through a window.
Item {
    id: root
    property var screen
    property real k: 1
    property real margin: 0
    readonly property size size: Qt.size((screen?.width ?? 1) * k + 2 * margin, (screen?.height ?? 1) * k)
    readonly property alias sharp: wall
    readonly property alias soft: blurred
    readonly property bool ready: picture.status === Image.Ready
    visible: false
    Item {
        id: wall
        width: root.size.width
        height: root.size.height
        layer.enabled: true
        clip: true
        Image {
            id: picture
            readonly property bool side: Wallpapers.multi && !Shale.isPrimary(root.screen?.name ?? "")
            readonly property string path: side ? Wallpapers.sidePicture(root.screen?.name ?? "") : Config.wallpaper
            readonly property var frame: Wallpapers.frameFor(path)
            readonly property var part: Frame.crop(implicitWidth, implicitHeight, wall.width, wall.height, frame)
            // As components/Wallpaper.qml reads it, so it is in memory already.
            readonly property real decode: (frame?.zoom ?? 1) > 1 ? 2 : 1
            asynchronous: true
            mipmap: true
            source: path ? "file://" + path : ""
            fillMode: Image.PreserveAspectCrop
            sourceSize.width: (root.screen?.width ?? 1) * decode
            sourceSize.height: (root.screen?.height ?? 1) * decode
            width: wall.width / part[2]
            height: wall.height / part[3]
            x: -part[0] * width
            y: -part[1] * height
        }
    }
    Item {
        id: blurred
        width: wall.width
        height: wall.height
        layer.enabled: true
        MultiEffect {
            anchors.fill: parent
            source: wall
            autoPaddingEnabled: false
            blurEnabled: true
            blur: 1
            blurMax: 48
        }
    }
}
