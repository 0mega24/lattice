import QtQuick
import QtQuick.Layouts
import qs.theme

// A text field: a quiet ground on the glass, as the fields of the ribbon.
// `prompt` is the character before the text.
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
    color: Colors.alpha(Colors.glassInk, 0.1)
    function focusInput() {
        input.forceActiveFocus();
    }
    RowLayout {
        anchors.fill: parent
        anchors.leftMargin: 12
        anchors.rightMargin: 12
        spacing: 10
        Label {
            text: root.prompt
            visible: text !== ""
            weight: Font.DemiBold
            color: Colors.accent
        }
        TextInput {
            id: input
            Layout.fillWidth: true
            color: Colors.glassInk
            font.family: Theme.faces.typed.family
            font.weight: Theme.faces.typed.weight
            font.variableAxes: Theme.faces.typed.axes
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
                use: "typed"
                color: Colors.faint
            }
        }
    }
}
