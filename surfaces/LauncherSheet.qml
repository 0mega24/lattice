import QtQuick
import qs.config
import qs.theme
import qs.components

// The hits above the line, in lanes of `most` rows, all as wide: each is filled from the top down, then the next one
// to the right, as a page of columns is read. The rows go right as they go up, along the cut. The lanes scroll sideways, each on
// its piece of glass, out of the screen at both sides.
Item {
    id: root
    property var results: []
    property int index: 0
    property int columns: 3
    property string mode: ""
    property bool alt: false
    property color glass: Colors.glass
    // The large picture of the chosen one shows.
    property bool shown: false
    readonly property real cell: Theme.rowHeight
    readonly property int most: Config.launcherRows
    // As on the line.
    readonly property int letters: Math.round(Config.launcherText * Config.textScale)
    signal picked(int i)
    signal chosen(int i)
    signal asked(int i)
    function laneX(lane) {
        return side + (lane - pos) * wide + body * Theme.tanChosen;
    }

    readonly property int rows: Math.max(1, Math.min(most, results.length))
    readonly property int lanes: Math.ceil(results.length / rows)
    readonly property int more: Math.max(0, lanes - columns)
    // At each side the end of the next piece shows.
    readonly property int side: 18
    readonly property int edge: 4
    readonly property real wide: Math.floor((width - 2 * side - (most * cell + 2 * edge) * Theme.tanChosen) / columns)
    // The scroll bar lies between the lanes and the line.
    readonly property real foot: more > 0 ? rail.thick + Config.pieceGap : 0
    readonly property real body: Math.max(0, height - foot)
    implicitHeight: rows * cell + 2 * edge + foot
    // How many columns stand on one piece: the small symbols share it.
    readonly property int joint: mode === ":" ? Math.ceil(columns / 8) : 1
    readonly property int pieces: Math.ceil(lanes / joint)
    // The cut between two lanes, at the middle of the sheet.
    function cut(lane) {
        return side + (lane - pos) * wide + body / 2 * Theme.tanChosen - 6;
    }
    Repeater {
        // Those in view and one more at each side.
        model: Math.ceil(root.columns / root.joint) + 3
        Piece {
            required property int index
            readonly property int nth: root.turn(index, Math.floor(root.first0 / root.joint), Math.ceil(root.columns / root.joint) + 3)
            readonly property real past: Theme.radiusPiece + root.body
            // The first and the last one run out of the screen, but no lane is wider than the others: behind a
            // few of them the glass goes on as a piece of its own.
            readonly property real from: nth > 0 ? root.cut(Math.min(root.lanes, nth * root.joint)) + Config.pieceGap / 2 : -past
            visible: nth >= 0 && nth < root.pieces + (root.lanes < root.columns ? 1 : 0)
            x: from
            width: (nth < root.pieces - (root.lanes < root.columns ? 0 : 1) ? root.cut(Math.min(root.lanes, (nth + 1) * root.joint)) - Config.pieceGap / 2 : root.width + past) - from
            height: root.body
            before: Theme.tanChosen
            color: root.glass
        }
    }

    // The first lane in view: between two of them while it is scrolled, a whole one at rest.
    property real first: 0
    readonly property real pos: chase.value
    Follow {
        id: chase
        goal: root.first
    }
    // The lane before the first one that shows, also on the way.
    readonly property int first0: Math.floor(pos) - 1
    // Which of the endless row a part of a pool of `n` stands for, from `low` on.
    function turn(i, low, n) {
        return low + ((i - low) % n + n) % n;
    }
    function home() {
        chase.slide = false;
        first = 0;
        chase.slide = true;
    }
    // While it is scrolled what is chosen follows the lanes, not the lanes what is chosen.
    property bool led: false
    function follow() {
        if (led)
            return;
        const lane = Math.floor(index / rows);
        first = Math.max(0, Math.min(Math.max(lane - columns + 1, Math.min(first, lane)), more));
    }
    onIndexChanged: follow()
    onMoreChanged: follow()
    // Scrolls to a place between the lanes; what is chosen stays in view.
    function show(lane) {
        first = Math.max(0, Math.min(more, lane));
        const now = Math.floor(index / rows);
        const to = Math.max(Math.ceil(first - 0.01), Math.min(Math.floor(first + columns - 0.99), now));
        led = true;
        if (to !== now)
            chosen(Math.min(results.length - 1, to * rows + index % rows));
        led = false;
    }
    function settle() {
        show(Math.round(first));
    }

    // One width for the keys, that of the longest, so the words after them stand in a line.
    TextMetrics {
        id: longest
        font.family: Theme.faces.key.family
        font.variableAxes: Theme.faces.key.axes
        font.weight: Theme.faces.key.weight
        font.pixelSize: root.letters
        text: root.mode === "?" ? root.results.reduce((a, r) => r.note.length > a.length ? r.note : a, "") : ""
    }
    // The row of the chosen one has no room for all of its name.
    TextMetrics {
        id: whole
        font.family: Theme.faces[root.mode === "#" ? "code" : "words"].family
        font.variableAxes: Theme.faces[root.mode === "#" ? "code" : "words"].axes
        font.weight: Theme.faces[root.mode === "#" ? "code" : "words"].weight
        font.pixelSize: root.letters
        text: root.results[root.index]?.name ?? ""
    }
    readonly property bool clipped: whole.advanceWidth > wide - (mode === "?" ? keyWide + 8 : 46) - 24
    readonly property real keyWide: Math.min(wide * 0.5, Math.ceil(longest.advanceWidth) + 26)

    Item {
        id: view
        width: parent.width
        height: Math.max(0, root.body - 2 * root.edge)
        y: root.edge
        clip: true
        Repeater {
            model: root.most * (root.columns + 3)
            Item {
                id: one
                required property int index
                readonly property int row: index % root.most
                readonly property int lane: root.turn(Math.floor(index / root.most), root.first0, root.columns + 3)
                readonly property int place: row < root.rows ? lane * root.rows + row : -1
                // Whole in view: 1. At the sides only the glass shows.
                readonly property real there: Math.max(0, Math.min(1, 1 + lane - root.pos, root.columns - lane + root.pos))
                readonly property var hit: root.results[place] ?? null
                readonly property bool on: place === root.index
                readonly property bool keys: root.mode === "?"
                readonly property bool sign: root.mode === ":"
                readonly property bool words: keys || root.mode === "#" && !hit?.clip && !hit?.icon
                visible: hit !== null && there > 0
                opacity: there
                width: root.wide
                height: root.cell
                y: view.height - (root.rows - row) * root.cell
                x: root.side + (lane - root.pos) * root.wide + (view.height - y - root.cell / 2) * Theme.tanChosen
                Piece {
                    // Inside its piece, 6 from each side of it, so the round corners have one center.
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
                    // Large above the sheet, it is not here too.
                    hit: one.on && root.shown ? ({
                            mark: "image"
                        }) : one.hit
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
                    font.pixelSize: root.letters
                }
                Label {
                    visible: !one.sign
                    use: root.mode === "#" ? "code" : "words"
                    anchors.verticalCenter: parent.verticalCenter
                    x: one.keys ? root.keyWide + 8 : one.words ? 14 : 46
                    width: one.width - x - (nth.visible || badge.visible ? 48 : 24)
                    text: one.hit?.name ?? ""
                    textFormat: Text.PlainText
                    maximumLineCount: 1
                    font.pixelSize: root.letters
                    color: Colors.glassInk
                }
                Icon {
                    id: badge
                    visible: name !== "" && !nth.visible
                    anchors.right: parent.right
                    anchors.rightMargin: 26
                    anchors.verticalCenter: parent.verticalCenter
                    name: one.hit?.badge ?? ""
                    size: 16
                    color: Colors.glassBright
                }
                Label {
                    id: nth
                    use: "key"
                    anchors.right: parent.right
                    anchors.rightMargin: one.sign ? 6 : 30
                    anchors.verticalCenter: parent.verticalCenter
                    visible: root.alt && one.place < 9 && !one.sign
                    text: one.place + 1
                    color: Colors.glassBright
                    font.pixelSize: root.letters
                }
                MouseArea {
                    id: over
                    anchors.fill: parent
                    hoverEnabled: true
                    cursorShape: Qt.PointingHandCursor
                    acceptedButtons: Qt.LeftButton | Qt.RightButton
                    onClicked: m => {
                        if (m.button === Qt.RightButton) {
                            root.chosen(one.place);
                            root.asked(one.place);
                        } else
                            root.picked(one.place);
                    }
                }
            }
        }
    }

    Item {
        id: rail
        readonly property int thick: 10
        width: parent.width
        height: thick
        y: parent.height - height
        visible: root.more > 0
        Rail {
            // On its side, the first lane at the left. It too runs out of the screen.
            anchors.centerIn: parent
            rotation: -90
            slant: 0
            height: parent.width - 2 * root.side
            past: root.side + 2 * width
            share: root.columns / Math.max(1, root.lanes)
            at: root.pos / Math.max(1, root.more)
            onAsked: t => root.show(t * root.more)
            onReleased: root.settle()
        }
    }
}
