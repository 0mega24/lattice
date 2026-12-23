pragma ComponentBehavior: Bound
import QtQuick
import "place.js" as Place

// The words that stand at the selection, on nothing but the dimmed screen: what to do with it (the large one is what
// enter does), its size and the options.
Item {
    id: root
    property var part: null // the selection on this screen
    property var whole: null // all of it
    property real pixels: 1 // of the picture, for one of the selection
    property var acts: [] // [key, words, off]; the first one is what enter does
    property var facts: [] // [key, words, not as usual]
    property bool drawing: false // the size alone, while the pointer draws
    property bool recording: false
    property var theme: null
    readonly property color accent: recording ? theme.record : theme.accent
    readonly property int size: theme.wordSize
    signal picked(string key)

    readonly property var place: part && whole ? Place.stand(part, width, height, column(actList), column(factList), row, Math.round(size * 1.1), 24) : null
    readonly property bool flat: !!place && place.kind !== "sides" && place.kind !== "side"
    // No room around the selection: the words are on it.
    readonly property bool inside: place?.kind === "inside" && !drawing
    readonly property var row: ({
            width: line(actList) + size * 3 + line(factList),
            height: size * 2.7
        })

    // Both ways to lay the words out have the same words, so each can be measured in the other.
    function each(list) {
        const out = [];
        for (let i = 0; i < list.count; i++)
            if (list.itemAt(i))
                out.push(list.itemAt(i));
        return out;
    }
    function column(list) {
        const all = each(list);
        return {
            width: Math.max(1, ...all.map(i => i.wide)),
            height: all.reduce((sum, i) => sum + i.tall, 0)
        };
    }
    function line(list) {
        const all = each(list);
        return all.reduce((sum, i) => sum + i.across, 0) + Math.max(0, all.length - 1) * size * 1.5;
    }

    component Block: Grid {
        property bool ended: false // the words end at the selection
        columns: root.flat ? 99 : 1
        columnSpacing: root.size * 1.5
        horizontalItemAlignment: ended ? Grid.AlignRight : Grid.AlignLeft
    }
    component Number: Words {
        theme: root.theme
        use: "title"
        font.pixelSize: Math.round(root.size * 2.3)
        font.letterSpacing: -1
    }
    component Entry: Item {
        id: entry
        property string key
        property string words
        property bool big: false
        property bool small: false
        property bool faded: false
        property bool lit: false
        readonly property bool ended: parent?.ended ?? false
        property var stacked: null // [upper, lower] while the words stand in a column
        readonly property real wide: stacked ? Math.max(upper.implicitWidth, lower.implicitWidth) : across
        readonly property real across: label.implicitWidth
        readonly property real tall: Math.round(root.size * (stacked ? 5.8 : big ? 2.74 : small ? 1.7 : 2.2))
        width: root.flat ? across : wide
        height: root.flat ? root.row.height : tall
        Words {
            id: label
            visible: !entry.stacked || root.flat
            anchors.verticalCenter: parent.verticalCenter
            x: entry.ended ? entry.width - implicitWidth : 0
            theme: root.theme
            use: entry.big ? "title" : "words"
            words: entry.words
            key: entry.key
            accent: root.accent
            color: entry.lit || touch.containsMouse && !entry.faded ? root.accent : root.theme.ink
            opacity: entry.faded ? 0.4 : entry.big || touch.containsMouse ? 1 : 0.85
            font.pixelSize: Math.round(root.size * (entry.big ? 1.58 : entry.small ? 0.84 : 1))
        }
        Number {
            id: upper
            visible: entry.stacked !== null && !root.flat
            x: entry.ended ? entry.width - implicitWidth : 0
            words: entry.stacked?.[0] ?? ""
        }
        Number {
            id: lower
            visible: upper.visible
            x: upper.x + (entry.ended ? upper.implicitWidth - implicitWidth : 0)
            y: Math.round(root.size * 2.5)
            words: entry.stacked?.[1] ?? ""
            opacity: 0.6
        }
        MouseArea {
            id: touch
            anchors.fill: parent
            anchors.leftMargin: -10
            anchors.rightMargin: -10
            visible: entry.key !== ""
            hoverEnabled: true
            cursorShape: Qt.PointingHandCursor
            onClicked: if (!entry.faded)
                root.picked(entry.key)
        }
    }

    Block {
        ended: root.place?.acts.left ?? false
        x: root.place?.acts.x ?? 0
        y: root.place?.acts.y ?? 0
        visible: root.place !== null && !root.drawing
        Repeater {
            id: actList
            model: root.acts
            Entry {
                required property var modelData
                required property int index
                key: modelData[0]
                words: modelData[1]
                faded: !!modelData[2]
                big: index === 0
            }
        }
    }
    Block {
        ended: root.place?.facts.left ?? false
        x: root.flat ? (root.place?.acts.x ?? 0) + root.row.width - root.line(factList) : root.place?.facts.x ?? 0
        y: root.place?.facts.y ?? 0
        visible: root.place !== null
        Repeater {
            id: factList
            readonly property var numbers: root.whole ? [String(Math.round(root.whole.width * root.pixels)), String(Math.round(root.whole.height * root.pixels))] : ["", ""]
            // The size changes all the time while the pointer draws: only its words change then.
            model: [null].concat(root.facts)
            Entry {
                required property var modelData
                key: modelData?.[0] ?? ""
                words: modelData?.[1] ?? factList.numbers.join(" × ")
                stacked: modelData ? null : factList.numbers
                small: modelData !== null
                lit: !!modelData?.[2]
                visible: !root.drawing || !modelData
            }
        }
    }
}
