import QtQuick
import QtQuick.Layouts
import qs.theme

// A setting typed as text, saved with Enter. Lines up with the Entry rows
// around it (the key column stays empty).
RowLayout {
    id: root
    property string icon: ""
    property string label: ""
    property string value: ""
    property string placeholder: ""
    signal saved(string text)

    Layout.fillWidth: true
    Layout.leftMargin: Theme.gap + 2 + 18 + 10
    Layout.rightMargin: Theme.gap + 2
    implicitHeight: Theme.rowHeight + 4
    spacing: 10
    Icon {
        name: root.icon
        color: Colors.ink
    }
    Label {
        Layout.preferredWidth: 140
        text: root.label
    }
    Field {
        Layout.fillWidth: true
        implicitHeight: 32
        prompt: ""
        text: root.value
        placeholder: root.placeholder
        onAccepted: root.saved(text)
    }
}
