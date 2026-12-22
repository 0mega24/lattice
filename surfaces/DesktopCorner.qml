import QtQuick
import Quickshell
import Quickshell.Wayland

// A desktop widget in a surface of its own size. One screen-sized surface for all of them cost three
// full buffers per screen (100 MB at 4K), and each change redrew it. Clicks go through to the wallpaper.
PanelWindow {
    id: root
    default property alias content: holder.data
    property Item item
    // Room around the item for the text outline.
    readonly property int bleed: 4

    visible: item.opacity > 0 && item.width > 0 && item.height > 0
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
