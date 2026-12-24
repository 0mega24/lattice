pragma ComponentBehavior: Bound
import QtQuick
import qs.config
import qs.theme
import qs.components

// The line at the bottom, as that of the launcher: the words to find, the sections with one open, a word about the row in use, the keys.
Item {
    id: root
    property int letters: 15
    property color glass: Colors.glass
    property var sections: []
    property int section: 0
    property bool finding: false
    // What there is to say, and the keys that work: [[key, words], ...].
    property string said: ""
    property var keys: []
    readonly property alias field: input
    readonly property real gap: Config.pieceGap
    readonly property real past: Theme.radiusPiece + height
    // No room for both: the last piece has the keys until there is something to say.
    readonly property bool tight: width < Math.round(1600 * Config.textScale)
    signal picked(int i)

    Row {
        id: line
        x: -root.past
        height: root.height
        Item {
            width: root.past + Math.round((root.finding ? 480 : 210) * Config.textScale)
            height: root.height
            Behavior on width {
                Unfold {}
            }
            Piece {
                width: parent.width - root.gap / 2
                height: parent.height
                before: Theme.tanChosen
                color: root.glass
            }
            MouseArea {
                anchors.fill: parent
                cursorShape: Qt.IBeamCursor
                onClicked: input.forceActiveFocus()
            }
            Label {
                id: slash
                use: "key"
                x: root.past + 22
                height: parent.height
                text: "/"
                font.pixelSize: root.letters
                color: Colors.glassBright
            }
            TextInput {
                id: input
                x: slash.x + slash.width + 12
                width: parent.width - x - 24
                height: parent.height
                verticalAlignment: Text.AlignVCenter
                clip: true
                color: Colors.glassInk
                font.family: Theme.faces.typed.family
                font.variableAxes: Theme.faces.typed.axes
                font.weight: Theme.faces.typed.weight
                font.pixelSize: root.letters
                selectionColor: Colors.accent
                cursorDelegate: Rectangle {
                    width: 2
                    color: Colors.glassBright
                    visible: input.cursorVisible
                }
            }
            Label {
                x: input.x + 4
                height: parent.height
                visible: !input.text
                text: Tr.t("settings.find")
                font.pixelSize: root.letters
                color: Colors.glassFaint
            }
        }
        Repeater {
            model: root.sections
            Item {
                id: slice
                required property var modelData
                required property int index
                readonly property bool on: !root.finding && index === root.section
                property real n: on ? 1 : 0
                Behavior on n {
                    Unfold {}
                }
                width: Math.round(60 * Config.textScale) + (words.wide - 14) * n
                height: root.height
                Piece {
                    x: root.gap / 2
                    width: parent.width - root.gap
                    height: parent.height
                    before: Theme.tanChosen
                    color: Colors.blend(touch.containsMouse && !slice.on ? Colors.blend(root.glass, Colors.accent, 0.18) : root.glass, Colors.glassChosen, slice.n)
                }
                Icon {
                    id: sign
                    x: (Math.round(60 * Config.textScale) - width) / 2
                    anchors.verticalCenter: parent.verticalCenter
                    visible: !number.visible
                    name: slice.modelData[3]
                    size: 21
                    color: Colors.glassBright
                }
                Label {
                    id: number
                    use: "key"
                    visible: ShellState.altHeld
                    x: sign.x
                    width: sign.width
                    height: parent.height
                    horizontalAlignment: Text.AlignHCenter
                    text: slice.index + 1
                    font.pixelSize: root.letters
                    color: Colors.glassBright
                }
                Item {
                    id: words
                    readonly property real wide: (root.tight ? name.implicitWidth : flat ? name.implicitWidth + 12 + note.implicitWidth : Math.max(name.implicitWidth, note.implicitWidth)) + 34
                    // One line of words, or two where the line is set that tall.
                    readonly property bool flat: root.height < 3.4 * root.letters
                    x: Math.round(60 * Config.textScale) - 2
                    width: parent.width - x - 14
                    height: parent.height
                    clip: slice.n < 1
                    opacity: Math.max(0, slice.n * 3 - 2)
                    visible: opacity > 0
                    Label {
                        id: name
                        y: parent.flat ? (parent.height - height) / 2 : parent.height / 2 - root.letters * 1.38
                        height: Math.round(root.letters * 1.4)
                        text: slice.modelData[1]
                        weight: Font.Bold
                        font.pixelSize: root.letters
                        color: Colors.glassInk
                    }
                    Label {
                        id: note
                        visible: !root.tight
                        x: parent.flat ? name.implicitWidth + 12 : 0
                        y: parent.flat ? name.y : parent.height / 2 - root.letters * 0.02
                        height: name.height
                        text: slice.modelData[2]
                        font.pixelSize: root.letters
                        color: Colors.glassDim
                    }
                }
                MouseArea {
                    id: touch
                    anchors.fill: parent
                    hoverEnabled: true
                    cursorShape: Qt.PointingHandCursor
                    onClicked: root.picked(slice.index)
                }
            }
        }
    }
    Item {
        id: about
        readonly property bool telling: !root.tight || root.said !== ""
        x: line.x + line.width
        width: (root.tight ? root.width + root.past : end.x) - x
        height: parent.height
        Piece {
            x: root.gap / 2
            width: parent.width - root.gap
            height: parent.height
            before: Theme.tanChosen
            color: root.glass
        }
        Label {
            x: 28
            width: parent.width - x - 26 - (root.tight ? root.past : 0)
            height: parent.height
            visible: about.telling
            text: root.said
            textFormat: Text.PlainText
            wrapMode: Text.Wrap
            maximumLineCount: 2
            lineHeight: 0.98
            font.pixelSize: root.letters
            color: Colors.glassDim
        }
    }
    Item {
        id: end
        x: root.width - hints.width - 52
        width: root.width - x + root.past
        height: parent.height
        visible: !root.tight || !about.telling
        Behavior on x {
            enabled: !root.tight
            Glide {}
        }
        Piece {
            visible: !root.tight
            x: root.gap / 2
            width: parent.width
            height: parent.height
            before: Theme.tanChosen
            color: root.glass
        }
        Row {
            id: hints
            x: 28
            height: parent.height
            spacing: 20
            Repeater {
                model: root.keys
                Row {
                    id: hint
                    required property var modelData
                    height: parent.height
                    spacing: 7
                    Label {
                        use: "key"
                        height: parent.height
                        text: hint.modelData[0]
                        font.pixelSize: root.letters
                        color: Colors.glassBright
                    }
                    Label {
                        height: parent.height
                        text: hint.modelData[1]
                        font.pixelSize: root.letters
                        color: Colors.glassDim
                    }
                }
            }
        }
    }
}
