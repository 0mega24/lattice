pragma ComponentBehavior: Bound
import QtQuick
import qs.config
import qs.theme
import qs.services
import qs.components

// The shortcuts of the desktop: a picture and a name each, a slanted slice behind the one under the pointer. It moves
// among the others while it is dragged; a right click has its menu.
Grid {
    id: root
    property var screen: null
    property rect place
    readonly property bool ready: Shortcuts.list.length > 0
    readonly property real k: Config.textScale
    // Leaves the wallpaper free: a line, and the next one only when it is full.
    columns: Math.max(1, Config.shortcutColumns)
    spacing: Math.round(6 * k)
    // The order while one is dragged, by what they open.
    property var order: null
    property string carried: ""
    readonly property var shown: order ? order.map(o => Shortcuts.list.find(s => s.open === o)) : Shortcuts.list
    // While it is arranged an empty one says what to do.
    Words {
        visible: Shortcuts.list.length === 0
        text: Tr.t("shortcut.none")
        color: Colors.wallDim
    }
    Repeater {
        model: Shortcuts.list.length
        Item {
            id: cell
            required property int index
            readonly property var hit: root.shown[index] ?? null
            readonly property bool under: root.order ? hit?.open === root.carried : hand.containsMouse
            width: Math.round((Config.shortcutSize + 56) * root.k)
            height: Math.round((Config.shortcutSize + 42) * root.k)
            Piece {
                anchors.fill: parent
                before: Theme.tanChosen
                radius: Theme.radiusGroup
                color: Colors.alpha(Colors.wallInk, cell.under ? hand.pressed ? 0.3 : 0.18 : 0)
                Behavior on color {
                    ColorAnimation {
                        duration: Motion.moderate1
                    }
                }
            }
            Mark {
                anchors.horizontalCenter: parent.horizontalCenter
                y: Math.round(8 * root.k)
                size: Math.round(Config.shortcutSize * root.k)
                hit: cell.hit
                tone: Colors.wallInk
            }
            Words {
                anchors.bottom: parent.bottom
                anchors.bottomMargin: Math.round(7 * root.k)
                x: 8
                width: parent.width - 16
                horizontalAlignment: Text.AlignHCenter
                elide: Text.ElideRight
                text: cell.hit?.name ?? ""
            }
            MouseArea {
                id: hand
                anchors.fill: parent
                hoverEnabled: true
                acceptedButtons: Qt.LeftButton | Qt.RightButton
                cursorShape: Qt.PointingHandCursor
                property point from
                onPressed: m => {
                    from = Qt.point(m.x, m.y);
                    moved = false;
                }
                onPositionChanged: m => {
                    if (!(pressedButtons & Qt.LeftButton) || Config.fixed.includes("shortcuts"))
                        return;
                    if (!root.order) {
                        if (Math.hypot(m.x - from.x, m.y - from.y) < 10)
                            return;
                        root.carried = cell.hit.open;
                        root.order = Shortcuts.list.map(s => s.open);
                    }
                    const p = mapToItem(root, m.x, m.y), column = Math.floor(p.x / (cell.width + root.spacing)), row = Math.floor(p.y / (cell.height + root.spacing));
                    const n = root.order.length, to = Math.max(0, Math.min(n - 1, Math.max(0, row) * root.columns + Math.max(0, Math.min(root.columns - 1, column))));
                    if (root.order[to] === root.carried)
                        return;
                    const next = root.order.filter(o => o !== root.carried);
                    next.splice(to, 0, root.carried);
                    root.order = next;
                }
                onCanceled: root.order = null
                onReleased: if (root.order) {
                    Shortcuts.arrange(root.order);
                    moved = true;
                    root.order = null;
                }
                // The end of a drag is not a press.
                property bool moved: false
                onClicked: m => {
                    if (moved)
                        return;
                    if (m.button === Qt.RightButton) {
                        const at = mapToItem(null, m.x, m.y);
                        ShellState.shortcut = cell.hit.open;
                        ShellState.open("shortcut", root.screen, Qt.rect(root.place.x + at.x, root.place.y + at.y, 1, 1));
                    } else
                        cell.hit.run();
                }
            }
        }
    }
}
