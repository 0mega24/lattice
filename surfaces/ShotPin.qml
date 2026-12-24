import QtQuick
import Quickshell
import Quickshell.Wayland
import Quickshell.Widgets
import qs.config
import qs.theme
import qs.services
import qs.components

// A capture that stays on top of the windows: drag it, scroll to size it, and close it with a right
// click or its x.
PanelWindow {
    id: win
    required property var modelData
    readonly property real ratio: picture.implicitWidth > 0 ? picture.implicitHeight / picture.implicitWidth : 0.6
    // Fits in the set part of the screen, never larger than it was.
    // One made in the capture tool starts where it was taken, as large as it was.
    readonly property real fit: modelData.width ? modelData.width : Math.min(screen.width * Config.pinSize, screen.height * Config.pinSize / ratio, picture.implicitWidth || 400)
    property real zoom: 1
    property real across: modelData.x ?? (screen.width - fit) / 2
    property real above: modelData.y ?? (screen.height - fit * ratio) / 2
    screen: modelData.screen
    anchors {
        left: true
        top: true
    }
    margins {
        left: Math.round(win.across)
        top: Math.round(win.above)
    }
    implicitWidth: Math.max(40, Math.round(fit * zoom))
    implicitHeight: Math.max(24, Math.round(fit * zoom * ratio))
    visible: picture.status === Image.Ready
    color: "transparent"
    exclusionMode: ExclusionMode.Ignore
    WlrLayershell.layer: WlrLayer.Overlay
    WlrLayershell.namespace: "quickshell-shot"
    WlrLayershell.keyboardFocus: WlrKeyboardFocus.None

    ClippingRectangle {
        anchors.fill: parent
        radius: Theme.radiusRow
        color: Colors.layer1
        Image {
            id: picture
            anchors.fill: parent
            source: "file://" + win.modelData.file + "?" + win.modelData.id
            // Loaded once: a copy without a file is overwritten by the next one.
            cache: false
            mipmap: true
        }
    }
    Rectangle {
        anchors.fill: parent
        radius: Theme.radiusRow
        color: "transparent"
        border.width: mouse.containsMouse ? Theme.mini : 1
        border.color: mouse.containsMouse ? Colors.accent : Colors.alpha(Colors.ink, 0.25)
    }
    MouseArea {
        id: mouse
        property point from
        anchors.fill: parent
        hoverEnabled: true
        acceptedButtons: Qt.LeftButton | Qt.RightButton
        cursorShape: pressed ? Qt.ClosedHandCursor : Qt.OpenHandCursor
        onPressed: event => {
            if (event.button === Qt.RightButton)
                Shots.unpin(win.modelData.id);
            from = Qt.point(event.x, event.y);
        }
        // The window moves under the pointer, so each step counts from where it was pressed.
        onPositionChanged: event => {
            if (!pressed)
                return;
            win.across = Math.max(40 - win.width, Math.min(win.screen.width - 40, win.across + event.x - from.x));
            win.above = Math.max(0, Math.min(win.screen.height - 40, win.above + event.y - from.y));
        }
        onWheel: event => {
            const next = Math.max(0.2, Math.min(4, win.zoom * (event.angleDelta.y > 0 ? 1.1 : 1 / 1.1)));
            // Around the middle.
            win.across -= win.fit * (next - win.zoom) / 2;
            win.above -= win.fit * win.ratio * (next - win.zoom) / 2;
            win.zoom = next;
        }
    }
    Rectangle {
        anchors {
            right: parent.right
            top: parent.top
            margins: 6
        }
        visible: mouse.containsMouse || close.containsMouse
        width: 26
        height: 26
        radius: Theme.radiusRow
        color: Colors.alpha("black", 0.6)
        Icon {
            anchors.centerIn: parent
            name: "x"
            size: 14
            color: "white"
        }
        MouseArea {
            id: close
            anchors.fill: parent
            hoverEnabled: true
            cursorShape: Qt.PointingHandCursor
            onClicked: Shots.unpin(win.modelData.id)
        }
    }
}
