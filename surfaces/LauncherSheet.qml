import QtQuick
import qs.config
import qs.theme
import qs.components

// The rows above the line: at most `most`, the first at the bottom left. The rows go right as they go
// up, along the cut; the rest scrolls, with a bar on the same slant.
Item {
    id: root
    property var results: []
    property int index: 0
    property int columns: 3
    property string mode: ""
    property bool alt: false
    readonly property real cell: Theme.rowHeight
    readonly property int most: Config.launcherRows
    function px(size) {
        return Math.round(size * Config.textScale);
    }
    signal picked(int i)
    signal scrolled(int row)

    readonly property int rows: Math.ceil(results.length / columns)
    readonly property int shownRows: Math.min(most, rows)
    readonly property real lean: most * cell * Theme.tanChosen
    // The rows stand inside the pieces, which go from one side of the screen to the other.
    readonly property int side: 18
    readonly property int edge: 4
    readonly property real wide: Math.floor((width - 2 * side - lean - 26) / columns)
    implicitHeight: shownRows * cell + 2 * edge
    // How many columns stand on one piece: many small ones share it.
    readonly property int joint: Math.ceil(columns / 8)
    readonly property int pieces: Math.ceil(columns / joint)
    Repeater {
        model: root.pieces
        Piece {
            required property int index
            readonly property bool last: index === root.pieces - 1
            readonly property real past: Theme.radiusPiece + root.height
            readonly property real from: index ? root.side + index * root.joint * root.wide + root.height / 2 * Theme.tanChosen + gap / 2 - 6 : -past
            readonly property real gap: Config.pieceGap
            x: from
            width: (last ? root.width + past : root.side + (index + 1) * root.joint * root.wide + root.height / 2 * Theme.tanChosen - gap / 2 - 6) - from
            height: root.height
            before: Theme.tanChosen
            color: Colors.glass
        }
    }

    // The lowest row in view.
    property int first: 0
    property real pos: first
    property bool slide: true
    Behavior on pos {
        enabled: root.slide
        Glide {
            duration: Motion.moderate1
        }
    }
    function home() {
        slide = false;
        first = 0;
        slide = true;
    }
    function follow() {
        const row = Math.floor(index / columns);
        first = Math.max(0, Math.min(Math.max(row - most + 1, Math.min(first, row)), rows - shownRows));
    }
    onIndexChanged: follow()
    onRowsChanged: follow()

    // One width for the keys, that of the longest, so the words after them stand in a line.
    TextMetrics {
        id: longest
        font.family: Theme.faces.key.family
        font.variableAxes: Theme.faces.key.axes
        font.weight: Theme.faces.key.weight
        font.pixelSize: root.px(13)
        text: root.mode === "?" ? root.results.reduce((a, r) => r.note.length > a.length ? r.note : a, "") : ""
    }
    readonly property real keyWide: Math.min(wide * 0.5, Math.ceil(longest.advanceWidth) + 26)

    Item {
        id: view
        x: root.side
        width: parent.width - 2 * root.side
        height: parent.height - 2 * root.edge
        y: root.edge
        clip: true
        Repeater {
            // One row more than shows, for the way in.
            model: root.columns * (root.most + 2)
            Item {
                id: one
                required property int index
                readonly property int pool: root.most + 2
                readonly property int low: Math.floor(root.pos)
                readonly property int row: low + ((Math.floor(index / root.columns) - low) % pool + pool) % pool
                readonly property int place: row * root.columns + index % root.columns
                readonly property var hit: root.results[place] ?? null
                readonly property bool on: place === root.index
                readonly property bool keys: root.mode === "?"
                readonly property bool sign: root.mode === ":"
                readonly property bool words: keys || root.mode === "#" && !hit?.clip
                visible: hit !== null
                width: root.wide
                height: root.cell
                y: view.height - (row - root.pos + 1) * root.cell
                x: (index % root.columns) * root.wide + (view.height - y - root.cell / 2) * Theme.tanChosen
                Piece {
                    // Inside its piece, 6 from each side of it, so the round corners have one centre.
                    x: Config.pieceGap / 2
                    width: parent.width - Config.pieceGap - 12
                    height: parent.height - 4
                    y: 2
                    radius: Math.max(0, Theme.radiusPiece - 6)
                    before: Theme.tanChosen
                    color: one.on ? Colors.glassChosen : Colors.accent
                    opacity: one.on ? 1 : over.containsMouse ? 0.14 : 0
                    visible: opacity > 0
                }
                Mark {
                    hit: one.hit
                    visible: !one.words
                    size: one.sign ? 22 : 20
                    x: one.sign ? (parent.width - size) / 2 : 14
                    anchors.verticalCenter: parent.verticalCenter
                }
                Label {
                    use: "key"
                    visible: one.keys
                    x: 14
                    width: root.keyWide - 14
                    anchors.verticalCenter: parent.verticalCenter
                    text: one.hit?.note ?? ""
                    color: Colors.glassBright
                    font.pixelSize: root.px(13)
                }
                Label {
                    visible: !one.sign
                    use: root.mode === "#" ? "code" : "words"
                    anchors.verticalCenter: parent.verticalCenter
                    x: one.keys ? root.keyWide + 8 : one.words ? 14 : 46
                    width: one.width - x - (nth.visible ? 34 : 14)
                    text: one.hit?.name ?? ""
                    textFormat: Text.PlainText
                    maximumLineCount: 1
                    font.pixelSize: root.mode === "#" ? root.px(13) : Theme.textBody
                    color: Colors.glassInk
                }
                Label {
                    id: nth
                    use: "key"
                    anchors.right: parent.right
                    anchors.rightMargin: one.sign ? 6 : 14
                    anchors.verticalCenter: parent.verticalCenter
                    visible: root.alt && one.place < 9 && !one.sign
                    text: one.place + 1
                    color: Colors.glassBright
                    font.pixelSize: root.px(13)
                }
                MouseArea {
                    id: over
                    anchors.fill: parent
                    hoverEnabled: true
                    cursorShape: Qt.PointingHandCursor
                    onClicked: root.picked(one.place)
                }
            }
        }
    }

    // The scroll bar, along the cut. It has its room also when there is nothing to scroll.
    Item {
        id: bar
        readonly property int more: root.rows - root.shownRows
        visible: more > 0
        x: root.side + root.columns * root.wide + 14
        width: 3
        y: root.edge
        height: parent.height - 2 * root.edge
        function leanAt(y) {
            return (height - y) * Theme.tanChosen;
        }
        Cut {
            x: bar.leanAt(height / 2)
            width: 3
            height: parent.height
            color: Colors.accent
            opacity: 0.22
        }
        Cut {
            height: Math.max(20, bar.height * root.shownRows / Math.max(1, root.rows))
            width: 3
            y: (bar.height - height) * (1 - root.pos / Math.max(1, bar.more))
            x: bar.leanAt(y + height / 2)
            color: Colors.glassBright
        }
        MouseArea {
            x: -8
            width: root.lean + 20
            height: parent.height
            cursorShape: Qt.PointingHandCursor
            function go(y) {
                root.scrolled(Math.round((1 - Math.max(0, Math.min(1, y / height))) * bar.more));
            }
            onPressed: m => go(m.y)
            onPositionChanged: m => go(m.y)
        }
    }
}
