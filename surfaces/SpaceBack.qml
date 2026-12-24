import QtQuick
import QtQuick.Effects
import Quickshell
import Quickshell.Wayland
import qs.config
import qs.theme
import qs.services

// The screen behind the overview steps back: its workspace, drawn, blurred and dim, fades in over it. A window of its own, because the
// compositor would blur what is under the overview from the first moment on. It does not blur under quickshell-widgets
// (~/.config/shale/rules.lua). The bar stays as it is, down to `strip`.
PanelWindow {
    id: root
    property real shown: 0
    property real strip: 0
    // One of Spaces.on().
    property var space
    anchors {
        top: true
        bottom: true
        left: true
        right: true
    }
    color: "transparent"
    exclusionMode: ExclusionMode.Ignore
    mask: Region {}
    WlrLayershell.layer: WlrLayer.Overlay
    WlrLayershell.namespace: "quickshell-widgets"
    WlrLayershell.keyboardFocus: WlrKeyboardFocus.None
    readonly property color dim: Colors.alpha(Colors.ground, Config.overviewDim * shown)
    Rectangle {
        width: parent.width
        height: root.strip
        gradient: Gradient {
            GradientStop {
                position: 0
                color: Colors.alpha(root.dim, root.dim.a * 0.3)
            }
            GradientStop {
                position: 1
                color: root.dim
            }
        }
    }
    // A quarter of the size: it is blurred anyway.
    readonly property real k: 0.25
    SpaceWall {
        id: wall
        screen: root.screen
        k: root.k
    }
    SpacePicture {
        id: picture
        box: Qt.size(root.width, root.height)
        k: root.k
        windows: root.space?.windows ?? []
        wall: wall.sharp
        soft: wall.soft
    }
    Item {
        y: root.strip
        width: parent.width
        height: parent.height - y
        clip: true
        opacity: root.shown
        MultiEffect {
            y: -root.strip
            width: picture.width
            height: picture.height
            scale: 1 / root.k
            transformOrigin: Item.TopLeft
            source: picture
            autoPaddingEnabled: false
            blurEnabled: true
            blur: 1
            blurMax: 16
        }
        Rectangle {
            anchors.fill: parent
            color: Colors.alpha(Colors.ground, Config.overviewDim)
        }
    }
}
