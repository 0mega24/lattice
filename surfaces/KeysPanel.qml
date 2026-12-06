pragma ComponentBehavior: Bound
import QtQuick
import QtQuick.Layouts
import Quickshell
import qs.config
import qs.theme
import qs.services
import qs.components

// Every Shale binding, read live from the compositor, grouped and
// searchable. A combo bound twice is marked. Click or Enter runs it.
Item {
    id: root
    property int current: 0
    readonly property string termLower: field.text.trim().toLowerCase()
    readonly property var dupCombos: [].concat(...Keybinds.duplicates)
    readonly property var shown: {
        const order = ["shell", "windows", "scratchpads", "apps", "media"];
        return Keybinds.binds.filter(b => !termLower || `${b.keys} ${b.label} ${b.group}`.toLowerCase().includes(termLower)).sort((a, b) => order.indexOf(a.group) - order.indexOf(b.group));
    }
    onShownChanged: current = 0

    implicitWidth: Theme.panelWide
    implicitHeight: panel.implicitHeight

    function run(i) {
        const b = shown[i];
        if (!b)
            return;
        ShellState.close();
        Quickshell.execDetached(["sh", "-c", b.command]);
    }
    function handleKey(event) {
        if (event.key === Qt.Key_Down || (event.modifiers & Qt.ControlModifier && event.key === Qt.Key_J)) {
            current = Math.min(shown.length - 1, current + 1);
            return true;
        }
        if (event.key === Qt.Key_Up || (event.modifiers & Qt.ControlModifier && event.key === Qt.Key_K)) {
            current = Math.max(0, current - 1);
            return true;
        }
        return event.key === Qt.Key_Backspace && field.text !== "";
    }
    Component.onCompleted: {
        Keybinds.refresh();
        Qt.callLater(field.focusInput);
    }

    Panel {
        id: panel
        width: root.width
        title: "keys"
        crumb: ShellState.parents.keys ? "controls" : ""
        shortcut: "super ?"
        keys: [["↵", "run"], ["↑↓", "move"], ["esc", "close"]]
        Field {
            id: field
            Layout.fillWidth: true
            prompt: "?"
            placeholder: `filter ${Keybinds.binds.length} bindings`
            onAccepted: root.run(root.current)
        }
        ListView {
            id: list
            Layout.fillWidth: true
            Layout.topMargin: Theme.mini
            implicitHeight: 12 * (Theme.rowHeight - 4)
            clip: true
            model: root.shown
            currentIndex: root.current
            highlightMoveDuration: 0
            boundsBehavior: Flickable.StopAtBounds
            section.property: "group"
            section.delegate: Label {
                required property string section
                width: list.width
                height: 28
                leftPadding: Theme.gap + 2
                verticalAlignment: Text.AlignBottom
                text: section
                mono: true
                font.pixelSize: Theme.textHint
                color: Colors.faint
            }
            delegate: Entry {
                id: row
                required property var modelData
                required property int index
                readonly property bool dup: root.dupCombos.includes(modelData.combo)
                width: list.width
                implicitHeight: Theme.rowHeight - 4
                label: modelData.label
                value: dup ? "same action as another key" : ""
                valueColor: Colors.yellow
                selected: index === root.current
                onActivated: root.run(index)
                Label {
                    text: row.modelData.keys
                    mono: true
                    font.pixelSize: Theme.textSmall
                    color: Colors.accent
                }
            }
        }
    }
}
