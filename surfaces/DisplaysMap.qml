pragma ComponentBehavior: Bound
import QtQuick
import qs.config
import qs.theme
import qs.services
import qs.components

// The screens as they stand beside each other, to drag: edges and centers snap, and a screen dropped on a larger one mirrors it.
Item {
    id: root
    required property var draft
    property int letters: 15
    clip: true
    Binding {
        target: root.draft
        property: "room"
        value: Qt.size(root.width, root.height)
        when: root.width > 100
        restoreMode: Binding.RestoreNone
    }
    Repeater {
        model: root.draft.draft.length
        Rectangle {
            id: monitor
            required property int index
            readonly property var output: root.draft.draft[index]
            readonly property bool chosen: output.connector === root.draft.selectedConnector
            readonly property size logical: root.draft.logicalSize(output)
            readonly property string mirrorOf: root.draft.mirrors[output.connector] ?? ""
            readonly property var mapping: root.draft.mapping
            visible: output.enabled
            x: mapping.left + (output.x - mapping.x) * mapping.factor + Config.pieceGap / 4
            y: mapping.top + (output.y - mapping.y) * mapping.factor + Config.pieceGap / 4
            width: logical.width * mapping.factor - Config.pieceGap / 2
            height: logical.height * mapping.factor - Config.pieceGap / 2
            radius: Theme.radiusBar
            // Mirrors sit above their source so they stay grabbable.
            z: (chosen ? 2 : 0) + (mirrorOf ? 1 : 0) + 1
            color: chosen ? Colors.glassChosen : Colors.alpha(Colors.glassInk, press.containsMouse ? 0.2 : 0.12)
            Column {
                anchors.centerIn: parent
                width: Math.max(0, parent.width - 16)
                Label {
                    width: parent.width
                    horizontalAlignment: Text.AlignHCenter
                    text: monitor.output.connector
                    weight: Font.Bold
                    font.pixelSize: root.letters
                    color: Colors.glassInk
                }
                Label {
                    width: parent.width
                    // The rows beside the map have the size of the chosen one.
                    visible: monitor.mirrorOf !== "" || !monitor.chosen
                    horizontalAlignment: Text.AlignHCenter
                    text: monitor.mirrorOf ? Tr.t("displays.mirrors", {
                        name: monitor.mirrorOf
                    }) : monitor.output.width + " × " + monitor.output.height
                    font.pixelSize: root.letters
                    color: Colors.glassDim
                }
            }
            MouseArea {
                id: press
                anchors.fill: parent
                enabled: root.draft.editable
                hoverEnabled: true
                cursorShape: pressed ? Qt.ClosedHandCursor : Qt.OpenHandCursor
                preventStealing: true
                property point origin
                property point start
                onPressed: mouse => {
                    root.draft.selectedConnector = monitor.output.connector;
                    root.draft.dragMapping = Object.assign({}, root.draft.mapping);
                    origin = mapToItem(root, mouse.x, mouse.y);
                    start = Qt.point(monitor.output.x, monitor.output.y);
                }
                onPositionChanged: mouse => {
                    if (!pressed)
                        return;
                    const point = mapToItem(root, mouse.x, mouse.y);
                    root.draft.move(start.x + (point.x - origin.x) / root.draft.mapping.factor, start.y + (point.y - origin.y) / root.draft.mapping.factor);
                }
                onReleased: root.draft.dragMapping = null
                onCanceled: root.draft.dragMapping = null
            }
        }
    }
    Label {
        anchors.centerIn: parent
        visible: root.draft.draft.length === 0
        text: Displays.refreshing ? Tr.t("displays.reading") : Tr.t("displays.none")
        font.pixelSize: root.letters
        color: Colors.glassDim
    }
}
