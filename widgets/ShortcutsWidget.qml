pragma ComponentBehavior: Bound
import QtQuick
import qs.config
import qs.theme
import qs.services
import qs.components

// The shortcuts of the desktop: a picture and a name each, a slanted slice behind the one under the pointer. A right click asks
// whether it goes, and a click then takes it away.
Grid {
    id: root
    readonly property bool ready: Shortcuts.list.length > 0
    readonly property real k: Config.textScale
    // Leaves the wallpaper free: a line, and the next one only when it is full.
    columns: Math.max(1, Config.shortcutColumns)
    spacing: Math.round(6 * k)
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
            readonly property var hit: Shortcuts.list[index] ?? null
            property bool leaving: false
            width: Math.round((Config.shortcutSize + 56) * root.k)
            height: Math.round((Config.shortcutSize + 42) * root.k)
            Piece {
                anchors.fill: parent
                before: Theme.tanChosen
                radius: Theme.radiusGroup
                color: Colors.alpha(cell.leaving ? Colors.red : Colors.wallInk, hand.containsMouse ? hand.pressed ? 0.3 : 0.18 : 0)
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
            }
            Words {
                anchors.bottom: parent.bottom
                anchors.bottomMargin: Math.round(7 * root.k)
                x: 8
                width: parent.width - 16
                horizontalAlignment: Text.AlignHCenter
                elide: Text.ElideRight
                bold: cell.leaving
                text: cell.leaving ? Tr.t("shortcut.remove") : cell.hit?.name ?? ""
            }
            MouseArea {
                id: hand
                anchors.fill: parent
                hoverEnabled: true
                acceptedButtons: Qt.LeftButton | Qt.RightButton
                cursorShape: Qt.PointingHandCursor
                onExited: cell.leaving = false
                onClicked: m => {
                    if (m.button === Qt.RightButton)
                        cell.leaving = !cell.leaving;
                    else if (cell.leaving)
                        Shortcuts.remove(cell.hit.open);
                    else
                        cell.hit.run();
                }
            }
        }
    }
}
