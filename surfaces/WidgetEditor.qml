pragma ComponentBehavior: Bound
import QtQuick
import QtQuick.Layouts
import qs.theme
import qs.services
import qs.components

// Arranging the desktop widgets: drag them, or select with tab and move with the arrows. The bar
// under the island has the screens and what can be added.
Item {
    id: root
    required property var screen

    function handleKey(event) {
        const k = event.key, by = event.modifiers & Qt.ShiftModifier ? 10 : 1;
        if (event.modifiers & (Qt.ControlModifier | Qt.AltModifier))
            return false;
        const kind = Widgets.kinds.find(d => d[2] === event.text.toLowerCase());
        if (k === Qt.Key_Tab || k === Qt.Key_Backtab)
            Widgets.next(k === Qt.Key_Tab ? 1 : -1, screen);
        else if (k === Qt.Key_Left || k === Qt.Key_H)
            Widgets.nudge(-by, 0);
        else if (k === Qt.Key_Right || k === Qt.Key_L)
            Widgets.nudge(by, 0);
        else if (k === Qt.Key_Up || k === Qt.Key_K)
            Widgets.nudge(0, -by);
        else if (k === Qt.Key_Down || k === Qt.Key_J)
            Widgets.nudge(0, by);
        else if (k >= Qt.Key_1 && k <= Qt.Key_9)
            Widgets.toScreen(k - Qt.Key_1);
        else if (k === Qt.Key_X || k === Qt.Key_Delete)
            Widgets.remove();
        else if (k === Qt.Key_Return || k === Qt.Key_Enter)
            ShellState.close();
        else if (kind)
            Widgets.toggle(kind[0], screen);
        else
            return false;
        return true;
    }

    SelectArea {
        anchors.fill: parent
        screen: root.screen
    }

    Rectangle {
        anchors.horizontalCenter: parent.horizontalCenter
        y: Theme.barHeight + Theme.barInset
        width: Math.min(parent.width - 2 * Theme.barInset, content.implicitWidth + 28)
        height: content.implicitHeight + 24
        radius: Theme.radiusPanel
        color: Colors.panel
        MouseArea {
            anchors.fill: parent
        }
        ColumnLayout {
            id: content
            anchors.centerIn: parent
            spacing: 10
            RowLayout {
                spacing: 4
                Label {
                    Layout.leftMargin: 4
                    Layout.rightMargin: 12
                    text: "Widgets"
                    font.pixelSize: Theme.textLarge
                    font.weight: Font.DemiBold
                }
                // The screens as they stand.
                Item {
                    id: map
                    readonly property var all: Widgets.screens
                    readonly property real west: Math.min(...all.map(s => s.x))
                    readonly property real north: Math.min(...all.map(s => s.y))
                    readonly property real unit: 40 / Math.max(1, ...all.map(s => s.y + s.height - north))
                    visible: all.length > 1
                    implicitWidth: Math.max(...all.map(s => s.x + s.width - west)) * unit
                    implicitHeight: 40
                    Layout.rightMargin: 12
                    Repeater {
                        model: map.all
                        Rectangle {
                            id: tile
                            required property int index
                            required property var modelData
                            readonly property bool here: modelData.name === root.screen.name
                            x: (modelData.x - map.west) * map.unit
                            y: (modelData.y - map.north) * map.unit
                            width: modelData.width * map.unit - 2
                            height: modelData.height * map.unit - 2
                            radius: 3
                            color: here ? Colors.accent : tileMouse.containsMouse ? Colors.selected : Colors.layer3
                            Label {
                                anchors.centerIn: parent
                                text: tile.index + 1
                                font.pixelSize: Theme.textHint
                                color: tile.here ? Colors.onAccent : Colors.dim
                            }
                            MouseArea {
                                id: tileMouse
                                anchors.fill: parent
                                hoverEnabled: true
                                cursorShape: Qt.PointingHandCursor
                                onClicked: Widgets.toScreen(tile.index)
                            }
                        }
                    }
                }
                Repeater {
                    model: Widgets.kinds
                    Rectangle {
                        id: kind
                        required property var modelData
                        readonly property bool on: Widgets.on(root.screen).some(w => w.item === modelData[0])
                        implicitWidth: row.implicitWidth + 20
                        implicitHeight: 32
                        radius: Theme.radiusRow
                        color: on ? Colors.selected : kindMouse.containsMouse ? Colors.layer2 : "transparent"
                        Row {
                            id: row
                            anchors.centerIn: parent
                            spacing: 6
                            KeyText {
                                id: word
                                words: kind.modelData[1]
                                key: kind.modelData[2]
                                color: kind.on ? Colors.ink : Colors.dim
                            }
                            KeyChip {
                                anchors.verticalCenter: parent.verticalCenter
                                visible: !word.has
                                key: kind.modelData[2]
                            }
                        }
                        MouseArea {
                            id: kindMouse
                            anchors.fill: parent
                            hoverEnabled: true
                            cursorShape: Qt.PointingHandCursor
                            onClicked: Widgets.toggle(kind.modelData[0], root.screen)
                        }
                    }
                }
            }
            KeyHints {
                Layout.fillWidth: true
                Layout.leftMargin: 4
                spacing: 18
                keys: [["tab", "next"], ["h j k l", "move"], ["shift", "further"]].concat(Widgets.screens.length > 1 ? [["1-" + Widgets.screens.length, "screen"]] : []).concat([["x", "remove"], ["esc", "done"]])
                run: ({
                        "tab": () => Widgets.next(1, root.screen),
                        "x": () => Widgets.remove(),
                        "esc": () => ShellState.close()
                    })
            }
        }
    }
}
