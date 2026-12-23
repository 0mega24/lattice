import QtQuick
import Quickshell
import Quickshell.Wayland

// A desktop widget in a surface of its own size. One screen-sized surface for all of them cost three
// full buffers per screen (100 MB at 4K), and each change redrew it. Clicks go through to the wallpaper.
PanelWindow {
    id: root
    default property alias content: holder.data
    // Has `wanted`: whether it has anything to show here.
    property var item
    // Room around the item for the text outline.
    property int bleed: 4

    // Not by its size: a layout in a hidden window is never measured, so it would stay hidden.
    visible: item.wanted && item.opacity > 0
    implicitWidth: Math.max(1, item.width + 2 * bleed)
    implicitHeight: Math.max(1, item.height + 2 * bleed)
    color: "transparent"
    mask: Region {}
    exclusionMode: ExclusionMode.Ignore
    WlrLayershell.layer: WlrLayer.Bottom
    WlrLayershell.namespace: "quickshell-widgets"
    WlrLayershell.keyboardFocus: WlrKeyboardFocus.None

    Item {
        id: holder
        x: root.bleed
        y: root.bleed
    }
}
