import QtQuick
import QtQuick.Layouts
import qs.theme

// A text field in Carbon's shape: a layer fill with a bottom rule that turns
// accent while focused. `prompt` is the character before the text.
Rectangle {
    id: root
    property alias text: input.text
    property alias input: input
    property string prompt: "›"
    property string placeholder: ""
    property bool password: false
    // function(event) -> bool. Alt chords go here first, so a panel can use
    // them while the field has focus; TextInput would type Alt+1 as "1".
    property var altKeys: null
    signal accepted

    implicitHeight: 36
    implicitWidth: 240
    radius: Theme.radiusRow
    color: Colors.layer2
    function focusInput() {
        input.forceActiveFocus();
    }
    Rectangle {
        anchors.bottom: parent.bottom
        anchors.left: parent.left
        anchors.right: parent.right
        anchors.leftMargin: Theme.radiusRow
        anchors.rightMargin: Theme.radiusRow
        height: input.activeFocus ? 2 : 1
        color: input.activeFocus ? Colors.accent : Colors.rule
    }
    RowLayout {
        anchors.fill: parent
        anchors.leftMargin: 12
        anchors.rightMargin: 12
        spacing: 10
        Label {
            text: root.prompt
            visible: text !== ""
            mono: true
            font.weight: Font.DemiBold
            color: Colors.accent
        }
        TextInput {
            id: input
            Layout.fillWidth: true
            color: Colors.ink
            font.family: Theme.mono
            font.pixelSize: Theme.textBody
            selectionColor: Colors.selected
            selectedTextColor: Colors.ink
            echoMode: root.password ? TextInput.Password : TextInput.Normal
            clip: true
            onAccepted: root.accepted()
            Keys.onPressed: event => {
                if (event.modifiers & Qt.AltModifier && root.altKeys)
                    event.accepted = root.altKeys(event);
            }
            Label {
                anchors.verticalCenter: parent.verticalCenter
                visible: !input.text && !input.preeditText
                text: root.placeholder
                mono: true
                color: Colors.faint
            }
        }
    }
}
