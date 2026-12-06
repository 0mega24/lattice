pragma ComponentBehavior: Bound
import QtQuick
import qs.config
import qs.theme
import qs.services
import qs.components

Item {
    id: root
    property rect capture: Qt.rect(0, 0, 0, 0)
    property bool active: false
    readonly property bool intersectsScreen: capture.width > 0 && capture.height > 0 && capture.x < width && capture.y < height && capture.x + capture.width > 0 && capture.y + capture.height > 0

    opacity: active && capture.width > 0 && capture.height > 0 ? 1 : 0
    visible: opacity > 0
    clip: true
    Behavior on opacity {
        NumberAnimation {
            duration: Motion.moderate1
            easing.type: Easing.InOutQuad
        }
    }

    // Four disjoint rectangles leave the captured pixels untouched. Clamping
    // also dims the whole screen when the capture is on another monitor.
    readonly property real captureLeft: Math.max(0, Math.min(width, capture.x))
    readonly property real captureRight: Math.max(0, Math.min(width, capture.x + capture.width))
    readonly property real captureTop: Math.max(0, Math.min(height, capture.y))
    readonly property real captureBottom: Math.max(0, Math.min(height, capture.y + capture.height))
    Repeater {
        model: [Qt.rect(0, 0, root.width, root.captureTop), Qt.rect(0, root.captureBottom, root.width, root.height - root.captureBottom), Qt.rect(0, root.captureTop, root.captureLeft, root.captureBottom - root.captureTop), Qt.rect(root.captureRight, root.captureTop, root.width - root.captureRight, root.captureBottom - root.captureTop)]
        Rectangle {
            required property rect modelData
            x: modelData.x
            y: modelData.y
            width: modelData.width
            height: modelData.height
            color: Qt.rgba(0, 0, 0, 0.1)
        }
    }

    Item {
        anchors.fill: parent
        visible: root.intersectsScreen
        // Every stroke sits outside the capture, including the contrast shadow.
        Repeater {
            model: 3
            Rectangle {
                required property int index
                readonly property int spread: index + 3
                x: root.capture.x - spread
                y: root.capture.y - spread
                width: root.capture.width + spread * 2
                height: root.capture.height + spread * 2
                color: "transparent"
                border.width: 1
                border.color: Colors.alpha("black", 0.18 / (index + 1))
            }
        }
        Rectangle {
            x: root.capture.x - 2
            y: root.capture.y - 2
            width: root.capture.width + 4
            height: root.capture.height + 4
            color: "transparent"
            border.width: 1
            border.color: Colors.alpha(Colors.red, 0.45)
        }
        Repeater {
            model: 4
            Item {
                id: corner
                required property int index
                readonly property bool isRight: index % 2 === 1
                readonly property bool isBottom: index >= 2
                width: Math.min(20, root.capture.width / 2 + 3)
                height: Math.min(20, root.capture.height / 2 + 3)
                x: isRight ? root.capture.x + root.capture.width + 3 - width : root.capture.x - 3
                y: isBottom ? root.capture.y + root.capture.height + 3 - height : root.capture.y - 3
                Rectangle {
                    width: parent.width
                    height: 2
                    y: corner.isBottom ? parent.height - height : 0
                    radius: 1
                    color: Colors.red
                }
                Rectangle {
                    width: 2
                    height: parent.height
                    x: corner.isRight ? parent.width - width : 0
                    radius: 1
                    color: Colors.red
                }
            }
        }
    }
}
