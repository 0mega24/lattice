import QtQuick
import Quickshell
import Quickshell.Wayland
import qs.theme
import qs.services

// The box of a drag on the desktop (Widgets.box), a window on each display that it touches. It is made when the box gets there, so it
// lies over all else in its layer: the widgets, and below the windows.
PanelWindow {
    id: win
    required property var modelData
    readonly property rect box: Qt.rect(Widgets.box.x - modelData.x, Widgets.box.y - modelData.y, Widgets.box.width, Widgets.box.height)
    screen: modelData
    visible: Widgets.boxed && box.x < modelData.width && box.x + box.width > 0 && box.y < modelData.height && box.y + box.height > 0
    anchors {
        top: true
        bottom: true
        left: true
        right: true
    }
    color: "transparent"
    mask: Region {}
    exclusionMode: ExclusionMode.Ignore
    // As the widgets, which are above the windows while they are being arranged.
    WlrLayershell.layer: Widgets.editing ? WlrLayer.Top : WlrLayer.Bottom
    WlrLayershell.namespace: "quickshell-widgets"
    WlrLayershell.keyboardFocus: WlrKeyboardFocus.None
    Rectangle {
        x: win.box.x
        y: win.box.y
        width: win.box.width
        height: win.box.height
        radius: Theme.radiusChip
        color: Colors.alpha(Colors.accent, 0.16)
        border.width: 1
        border.color: Colors.accent
    }
}
