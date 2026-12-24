import QtQuick
import qs.theme
import qs.components

// What a piece says of a workspace, in the bar and in the overview: its name, the icons of its windows, a title, and at the right a
// note. What has no room does not show.
Item {
    id: root
    property string name
    property color ink: Colors.glassInk
    property var icons: []
    property string title
    // The title is only there with all its letters.
    property bool whole: false
    property string note
    property real pad: 13
    property real tail: pad
    property real size: 17
    property real gap: 7
    property real letters: Theme.textBar
    readonly property real wanted: head + strip + (title ? words.implicitWidth + gap + 3 : 0) + tail
    // The title has only as much room as this.
    property real most: Infinity
    readonly property real head: pad + number.implicitWidth
    readonly property real strip: icons.length ? icons.length * (size + gap) + 3 : 0
    readonly property real noteAt: width - tail - (told.visible ? told.implicitWidth + 2 * gap : 0)
    clip: true
    Label {
        id: number
        x: root.pad
        height: parent.height
        text: root.name
        weight: Font.Bold
        font.pixelSize: root.letters
        color: root.ink
    }
    Repeater {
        id: signs
        model: root.icons
        AppIcon {
            required property string modelData
            required property int index
            x: root.head + root.gap + 3 + index * (root.size + root.gap)
            anchors.verticalCenter: parent.verticalCenter
            size: root.size
            source: modelData
            // The next one comes as its room does.
            opacity: Math.max(0, Math.min(1, (root.width - x - size) / 8))
        }
    }
    Label {
        id: words
        x: root.head + root.strip + root.gap + 3
        width: Math.max(0, Math.min(implicitWidth, root.noteAt - x))
        height: parent.height
        visible: width > 20 && (!root.whole || width >= implicitWidth)
        text: root.title
        textFormat: Text.PlainText
        maximumLineCount: 1
        weight: Font.Bold
        font.pixelSize: root.letters
        color: Colors.glassInk
    }
    Label {
        id: told
        x: root.width - root.tail - implicitWidth
        height: parent.height
        visible: root.note !== "" && x > root.head + root.strip + 80
        text: root.note
        font.pixelSize: root.letters
        color: Colors.glassDim
    }
}
