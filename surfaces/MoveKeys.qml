pragma ComponentBehavior: Bound
import QtQuick
import Quickshell
import Quickshell.Wayland
import qs.config
import qs.theme
import qs.services
import qs.components

// The keys of a window that the keys move (`shalec node --pick-place`): first a letter on each window it can go to, then one on each side of
// that window, on glass as large as the part it takes. Shale has the keyboard and draws the preview in the middle.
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
                // What the row of tabs takes of the top of this part.
                readonly property real taken: win.row ? Math.max(0, win.row.y + win.row.height - box.y) : 0
                // On a window, in the middle of it. For a side a bar along that side; the upright bars end where the others begin. The row of tabs is a bar of its own.
                WindowKey {
                    id: one
                    readonly property bool lies: part.way === "j" || part.way === "k"
                    readonly property bool tabs: part.way === "t"
                    readonly property bool stands: part.way === "h" || part.way === "l"
                    readonly property real rim: Config.pieceGap
                    readonly property real corner: tall + 2 * rim
                    key: part.modelData.key
                    x: part.way === "h" ? rim : part.way === "l" ? part.width - width - rim : (part.width - width) / 2
                    y: part.way === "k" ? rim + part.taken : stands ? corner + part.taken : part.way === "j" ? part.height - height - rim : (part.height - height) / 2
                    Binding on width {
                        when: one.lies || one.tabs
                        value: part.width - (one.tabs ? 0 : 2 * one.rim)
                    }
                    Binding on height {
                        when: one.stands || one.tabs
                        value: one.tabs ? part.height : Math.max(one.tall, part.height - 2 * one.corner - part.taken)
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
