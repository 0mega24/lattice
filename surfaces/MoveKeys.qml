pragma ComponentBehavior: Bound
import QtQuick
import Quickshell
import Quickshell.Wayland
import qs.config
import qs.theme
import qs.services
import qs.components

// The keys of a window that the keys move (`shalec node --pick-place`): first a letter on each window it can go to, then one on each side of
// that window, on a thin bar along it. Shale has the keyboard and draws the preview in the middle.
Variants {
    model: Shale.pick_place ? Quickshell.screens : []
    PanelWindow {
        id: win
        required property var modelData
        readonly property var home: Shale.screenFor(modelData.name)
        readonly property bool sides: Shale.pick_place?.step === "edge"
        readonly property var row: Shale.pick_place?.next.find(n => n.key === "t" && sides)?.box ?? null
        function here(box) {
            const s = home?.box, x = box.x + box.width / 2, y = box.y + box.height / 2;
            return !!s && x >= s.x && x < s.x + s.width && y >= s.y && y < s.y + s.height;
        }
        screen: modelData
        anchors {
            top: true
            bottom: true
            left: true
            right: true
        }
        color: "transparent"
        mask: Region {}
        exclusionMode: ExclusionMode.Ignore
        WlrLayershell.layer: WlrLayer.Overlay
        WlrLayershell.namespace: "quickshell-move"
        WlrLayershell.keyboardFocus: WlrKeyboardFocus.None
        Repeater {
            model: (Shale.pick_place?.next ?? []).filter(n => win.here(n.box))
            Place {
                id: part
                required property var modelData
                readonly property string way: win.sides ? modelData.key : ""
                box: modelData.box
                Anim on opacity {
                    from: 0
                    to: 1
                }
                Anim on scale {
                    from: 0.94
                    to: 1
                }
                // What the row of tabs takes of the top of this part.
                readonly property real taken: win.row ? Math.max(0, win.row.y + win.row.height - box.y) : 0
                readonly property bool lies: way === "j" || way === "k"
                readonly property bool stands: way === "h" || way === "l"
                // The whole of what the key takes, but for a side.
                Rectangle {
                    visible: !win.sides || part.way === "t"
                    anchors.fill: parent
                    radius: Math.min(Theme.radiusPanel, height / 2)
                    color: Colors.alpha(Colors.accent, 0.2)
                }
                Rectangle {
                    id: bar
                    readonly property int thick: 6
                    readonly property int inset: 12
                    visible: part.lies || part.stands
                    width: part.lies ? part.width / 3 : thick
                    height: part.stands ? part.height / 3 : thick
                    radius: thick / 2
                    color: Colors.alpha(Colors.accent, 0.9)
                    x: part.way === "h" ? inset : part.way === "l" ? part.width - inset - width : (part.width - width) / 2
                    y: part.way === "k" ? inset + part.taken : part.way === "j" ? part.height - inset - height : (part.height - height) / 2
                }
                Rectangle {
                    readonly property Item base: bar.visible ? bar : part
                    readonly property point at: bar.visible ? Qt.point(bar.x, bar.y) : Qt.point(0, 0)
                    width: Math.round(30 * Config.textScale)
                    height: width
                    radius: Theme.radiusChip
                    color: Colors.ground
                    border.width: 1
                    border.color: Colors.ink
                    // The one of the row stands at its start, clear of the one of the upper side.
                    x: part.way === "t" ? bar.inset : Math.max(2, Math.min(part.width - width - 2, at.x + (base.width - width) / 2))
                    y: Math.max(2, Math.min(part.height - height - 2, at.y + (base.height - height) / 2))
                    Label {
                        anchors.centerIn: parent
                        text: part.modelData.key === "space" ? "\u2423" : part.modelData.key
                        textFormat: Text.PlainText
                        use: "key"
                        weight: Font.Bold
                        font.pixelSize: Math.round(16 * Config.textScale)
                        color: Colors.ink
                    }
                }
            }
        }
        // A window alone has nowhere to go.
        Place {
            id: alone
            readonly property var window: Shale.windows[Shale.pick_place?.window] ?? null
            box: window?.box ?? null
            Piece {
                visible: Shale.pick_place?.next.length === 0 && alone.box !== null && win.here(alone.box)
                anchors.centerIn: parent
                width: hint.width + 28
                height: Math.round(Config.controlsHeight * Config.textScale)
                color: Colors.glassBand
                WordKey {
                    id: hint
                    anchors.centerIn: parent
                    key: "esc"
                    words: Tr.t("key.cancel")
                    font.pixelSize: Math.round(Config.controlsText * Config.textScale)
                }
            }
        }
    }

    component Place: Item {
        property var box: null
        x: (box?.x ?? 0) - (win.home?.area.x ?? 0)
        y: (box?.y ?? 0) - (win.home?.area.y ?? 0)
        width: box?.width ?? 0
        height: box?.height ?? 0
    }
}
