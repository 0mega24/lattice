import QtQuick
import QtQuick.Layouts
import qs.theme
import qs.config

// The anatomy every surface shares: a header (where you are, the shortcut
// that opens it, close), the body, and a footer that lists the keys that
// work right now. handleKey() routes a key press to the matching row.
Item {
    id: root
    property string crumb: ""
    property string title: ""
    property string shortcut: ""
    // [[key, label], ...] for the footer.
    property var keys: []
    property bool showClose: true
    property int focusIndex: -1
    default property alias body: bodyColumn.data

    implicitWidth: Theme.panelNarrow
    implicitHeight: column.implicitHeight

    // Rows and buttons in reading order: anything visible with activate() and a key.
    function targets() {
        const found = [];
        function walk(item) {
            for (const child of item.children) {
                if (!child.visible)
                    continue;
                if (typeof child.activate === "function" && child.key !== undefined)
                    found.push(child);
                else
                    walk(child);
            }
        }
        walk(bodyColumn);
        return found;
    }
    function setFocus(i) {
        const list = targets();
        for (const [n, t] of list.entries())
            if (t.focused !== undefined)
                t.focused = n === i;
        focusIndex = i;
    }
    // Returns true when the panel used the key.
    function handleKey(event) {
        const list = targets();
        if (event.key === Qt.Key_Down || (event.key === Qt.Key_J && event.modifiers & Qt.ControlModifier)) {
            setFocus(Math.min(list.length - 1, focusIndex + 1));
            return true;
        }
        if (event.key === Qt.Key_Up || (event.key === Qt.Key_K && event.modifiers & Qt.ControlModifier)) {
            setFocus(Math.max(0, focusIndex - 1));
            return true;
        }
        const current = focusIndex >= 0 && focusIndex < list.length ? list[focusIndex] : null;
        if (current && (event.key === Qt.Key_Return || event.key === Qt.Key_Enter || event.key === Qt.Key_Space)) {
            current.activate();
            return true;
        }
        if (current && current.adjusted && (event.key === Qt.Key_H || event.key === Qt.Key_L || event.key === Qt.Key_Left || event.key === Qt.Key_Right)) {
            current.adjusted(event.key === Qt.Key_H || event.key === Qt.Key_Left ? -1 : 1);
            return true;
        }
        if (current && typeof current.dismiss === "function" && event.text === "x") {
            current.dismiss();
            return true;
        }
        if (event.text.length === 1 && !(event.modifiers & (Qt.ControlModifier | Qt.AltModifier))) {
            const hit = list.find(t => t.key === event.text);
            if (hit) {
                hit.activate();
                return true;
            }
        }
        return false;
    }
    onVisibleChanged: if (!visible)
        setFocus(-1)

    ColumnLayout {
        id: column
        width: root.width
        spacing: 0
        RowLayout {
            Layout.fillWidth: true
            Layout.preferredHeight: 44
            Layout.leftMargin: Theme.pad
            Layout.rightMargin: 10
            spacing: 6
            Label {
                visible: root.crumb !== ""
                text: root.crumb + " /"
                color: Colors.faint
                MouseArea {
                    anchors.fill: parent
                    cursorShape: Qt.PointingHandCursor
                    onClicked: ShellState.back()
                }
            }
            Label {
                Layout.fillWidth: true
                text: root.title
                font.weight: Font.DemiBold
            }
            Label {
                visible: root.shortcut !== ""
                text: root.shortcut
                mono: true
                font.pixelSize: Theme.textHint
                color: Colors.faint
            }
            Rectangle {
                visible: root.showClose
                implicitWidth: 26
                implicitHeight: 26
                radius: Theme.radiusRow
                color: closeMouse.containsMouse ? Colors.layer3 : "transparent"
                Icon {
                    anchors.centerIn: parent
                    name: "x"
                    size: 14
                    color: Colors.dim
                }
                MouseArea {
                    id: closeMouse
                    anchors.fill: parent
                    hoverEnabled: true
                    cursorShape: Qt.PointingHandCursor
                    onClicked: ShellState.close()
                }
            }
        }
        Rectangle {
            Layout.fillWidth: true
            implicitHeight: 1
            color: Colors.rule
        }
        ColumnLayout {
            id: bodyColumn
            Layout.fillWidth: true
            Layout.margins: Theme.gap
            spacing: Theme.mini
        }
        Rectangle {
            Layout.fillWidth: true
            implicitHeight: 1
            color: Colors.rule
            visible: root.keys.length > 0
        }
        Flow {
            Layout.fillWidth: true
            Layout.leftMargin: Theme.pad
            Layout.rightMargin: Theme.pad
            Layout.topMargin: 9
            Layout.bottomMargin: 9
            visible: root.keys.length > 0
            spacing: 14
            Repeater {
                model: root.keys
                Row {
                    required property var modelData
                    spacing: 6
                    KeyChip {
                        key: parent.modelData[0]
                    }
                    Label {
                        text: parent.modelData[1]
                        mono: true
                        font.pixelSize: Theme.textHint
                        color: Colors.faint
                        height: 18
                    }
                }
            }
        }
    }
}
