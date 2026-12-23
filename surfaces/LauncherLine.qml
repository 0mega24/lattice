import QtQuick
import qs.config
import qs.theme
import qs.components

// The line of the launcher and the sheet above it. The first character picks the source (Config.launcherModes):
// apps (none), @ windows, > run, = sums, : symbols, ? keys, # clipboard, ! actions of the shell. ^ or up lifts
// all apps. Enter runs the chosen one, alt with a digit one of the first nine.
Item {
    id: root
    property alias query: field.text
    // How far it is in, 0 to 1.
    property real open: 1
    function px(size) {
        return Math.round(size * Config.textScale);
    }

    readonly property real tall: px(Config.launcherHeight)
    // The slant of the cut that is `e` steps from the middle of the chosen one, whose own two cuts are upright.
    function cut(e) {
        return Theme.tan * (Config.launcherStraight ? Math.max(0, Math.min(1, Math.abs(e) - 0.5)) : 1);
    }
    // Three places with fixed ends: the typed words, the hits, the modes. Nothing typed: only a slash.
    readonly property bool typing: query !== ""
    readonly property real typeTo: !typing ? px(58) : from.mode === ">" ? hintsAt - px(260) : from.mode === "=" ? px(420) : px(280)
    property real typeWide: typeTo
    Behavior on typeWide {
        Glide {}
    }
    readonly property real hintsAt: width - modes.width - 48
    property bool alt: false

    // Counts on past the ends, so the line can turn as a circle.
    property int at: 0
    readonly property var results: from.results
    readonly property int many: results.length
    readonly property int index: many ? ((at % many) + many) % many : 0
    readonly property var hit: results[index] ?? null

    // The sheet above the line. The apps rise when asked, the modes with long words by themselves.
    property bool asked: false
    readonly property bool wide: "@:?#!".includes(from.mode || " ")
    readonly property bool up: many > 0 && (wide || asked && !from.mode)
    property real rise: up ? 1 : 0
    Behavior on rise {
        Glide {}
    }
    property real sheetTall: up ? sheet.implicitHeight + 14 : 0
    Behavior on sheetTall {
        Glide {}
    }

    function home() {
        at = 0;
        row.home();
        sheet.home();
    }
    onQueryChanged: home()
    function go(i) {
        at += i - index;
    }
    function move(by) {
        if (many)
            row.circle && !up ? at += by : go(((index + by) % many + many) % many);
    }
    function higher() {
        const c = sheet.columns;
        if (!up)
            asked = !from.mode;
        else if (index + c < many)
            go(index + c);
        else
            // From the last whole row to a shorter one, then round to the first.
            go(Math.floor(index / c) < Math.floor((many - 1) / c) ? many - 1 : index % c);
    }
    function lower() {
        const c = sheet.columns;
        if (up && index >= c)
            go(index - c);
        else if (up && wide)
            go(Math.min(many - 1, Math.floor((many - 1) / c) * c + index));
        else
            asked = false;
    }
    function run(i) {
        const hit = results[i];
        if (!hit)
            return;
        // Before: what the hit opens must not be closed again.
        ShellState.close();
        hit.run();
    }
    // The rest of the best name, when it starts with what was typed.
    readonly property string rest: {
        const name = hit?.name ?? "";
        return !from.mode && query && name.toLowerCase().startsWith(query.toLowerCase()) ? name.slice(query.length) : "";
    }

    LauncherSources {
        id: from
        query: root.query
        onModeChanged: root.asked = false
    }
    // The query that opened it, and a new one while it is open (IPC `launcher QUERY`).
    Connections {
        target: ShellState
        function onLauncherQueryChanged() {
            field.text = ShellState.launcherQuery;
        }
    }
    Component.onCompleted: {
        field.text = ShellState.launcherQuery;
        field.forceActiveFocus();
    }

    // One quiet, dark glass; the windows below show through all of it.
    Rectangle {
        id: ground
        width: parent.width
        height: root.tall + root.sheetTall
        y: parent.height - height * root.open + Config.launcherGap * (1 - root.open)
        color: Colors.glass
        clip: true
        MouseArea {
            anchors.fill: parent
        }
        WheelHandler {
            property real turned: 0
            acceptedDevices: PointerDevice.Mouse | PointerDevice.TouchPad
            onWheel: w => {
                turned += w.angleDelta.y || w.angleDelta.x;
                const n = Math.trunc(turned / 120);
                turned -= n * 120;
                if (n && root.up)
                    n > 0 ? root.higher() : (root.wide || root.index >= sheet.columns) && root.lower();
                else if (n)
                    root.move(-n);
            }
        }

        LauncherSheet {
            id: sheet
            x: 18
            width: parent.width - 36
            height: implicitHeight
            y: parent.height - root.tall - 6 - height
            visible: root.rise > 0.01
            opacity: root.rise
            results: root.results
            index: root.index
            mode: from.mode
            alt: root.alt
            columns: Math.max(1, Math.round(({
                    "@": 3,
                    "?": 4,
                    "#": 3,
                    ":": 24,
                    "!": 6
                }[from.mode] ?? 7) * Math.min(1.5, width / 1884)))
            onPicked: i => root.run(i)
            onScrolled: r => root.go(Math.min(root.many - 1, (r + (root.index >= (sheet.first + 1) * columns ? 1 : 0)) * columns + root.index % columns))
        }
        Rectangle {
            width: parent.width
            y: parent.height - root.tall - 1
            height: 1
            color: Colors.accent
            opacity: 0.25 * root.rise
        }

        Item {
            id: line
            y: parent.height - root.tall
            width: parent.width
            height: root.tall

            Label {
                use: "typed"
                x: 24
                anchors.verticalCenter: parent.verticalCenter
                text: "/"
                color: Colors.glassBright
                font.pixelSize: root.px(22)
                visible: !root.typing
            }
            // The typed words.
            Item {
                x: 22
                width: Math.max(10, root.typeWide - 22 - 18)
                height: parent.height
                clip: true
                TextInput {
                    id: field
                    anchors.verticalCenter: parent.verticalCenter
                    width: parent.width
                    focus: true
                    color: Colors.glassInk
                    font.family: Theme.faces.typed.family
                    font.variableAxes: Theme.faces.typed.axes
                    font.weight: Theme.faces.typed.weight
                    font.pixelSize: Theme.textTitle
                    selectionColor: Colors.accent
                    cursorDelegate: Rectangle {
                        width: 2
                        color: Colors.glassBright
                        visible: field.cursorVisible && root.typing
                    }
                    Keys.onReleased: event => {
                        if (event.key === Qt.Key_Alt)
                            root.alt = false;
                    }
                    Keys.onPressed: event => {
                        const k = event.key, ctrl = event.modifiers & Qt.ControlModifier, alt = event.modifiers & Qt.AltModifier;
                        event.accepted = true;
                        if (k === Qt.Key_Alt)
                            root.alt = true;
                        else if (event.text === "^" && !text)
                            root.asked = !root.asked;
                        else if (k === Qt.Key_Escape)
                            text ? text = "" : root.asked ? root.asked = false : ShellState.close();
                        else if (alt && k >= Qt.Key_1 && k <= Qt.Key_9)
                            root.run(k - Qt.Key_1);
                        else if (k === Qt.Key_Return || k === Qt.Key_Enter)
                            root.run(root.index);
                        else if (k === Qt.Key_Tab && root.rest)
                            text += root.rest;
                        else if (k === Qt.Key_Tab || ctrl && (k === Qt.Key_J || k === Qt.Key_N) || k === Qt.Key_Right && !ctrl)
                            root.move(1);
                        else if (k === Qt.Key_Backtab || ctrl && (k === Qt.Key_K || k === Qt.Key_P) || k === Qt.Key_Left && !ctrl)
                            root.move(-1);
                        else if (k === Qt.Key_Up)
                            root.higher();
                        else if (k === Qt.Key_Down)
                            root.lower();
                        else if (k === Qt.Key_PageDown || k === Qt.Key_PageUp)
                            root.move((k === Qt.Key_PageDown ? 1 : -1) * (root.up ? sheet.columns * sheet.most : 8));
                        else
                            event.accepted = false;
                    }
                }
                Label {
                    use: "typed"
                    x: field.contentWidth + 3
                    anchors.verticalCenter: parent.verticalCenter
                    width: Math.max(0, parent.width - x)
                    text: root.rest
                    color: Colors.glassFaint
                    font.pixelSize: Theme.textTitle
                }
            }
            Cut {
                x: root.typeWide - 1
                width: 2
                height: parent.height
                color: Colors.glassSeam
                opacity: 1 - root.rise
                // Upright too when the chosen one stands next to it.
                tan: root.many ? root.cut((row.pos * row.part - row.scroll) / row.part + 0.5) : Config.launcherStraight ? 0 : Theme.tan
            }

            // The hits: folded to their icons, the chosen one open. More than fit go round in a circle.
            Item {
                id: row
                x: root.typeWide
                width: Math.max(0, root.hintsAt - root.typeWide)
                height: parent.height
                readonly property real part: root.px(60)
                readonly property real openWide: root.px(from.mode === "=" ? 420 : 240)
                readonly property bool circle: root.many * part > root.hintsAt - root.px(58) + part
                property bool slide: true
                property real pos: root.at
                Behavior on pos {
                    // Risen, the words of the chosen one change in place.
                    enabled: row.slide && !root.up
                    Glide {}
                }
                property real fold: root.up ? 1 : 0
                Behavior on fold {
                    Glide {}
                }
                readonly property real thin: part * (1 - fold)
                readonly property real extra: (openWide - part) * (1 - fold) + width * fold
                // Keeps the chosen one in view, with a neighbour on each side.
                property real aim: 0
                property real scroll: aim
                Behavior on scroll {
                    enabled: row.slide
                    Glide {}
                }
                function follow() {
                    const here = root.at * part, room = root.hintsAt - root.typeTo;
                    const s = Math.max(here + openWide + part - room, Math.min(aim, here - part));
                    aim = circle ? s : Math.max(0, Math.min(s, root.many * part + openWide - part - room));
                }
                function home() {
                    slide = false;
                    aim = 0;
                    pos = Qt.binding(() => root.at);
                    slide = true;
                }
                Connections {
                    target: root
                    function onAtChanged() {
                        row.follow();
                    }
                }
                Repeater {
                    // In a mode that is a sheet the line shows only the chosen one.
                    model: root.wide ? Math.min(1, root.many) : root.many
                    Item {
                        id: slice
                        required property int modelData
                        readonly property int index: root.wide ? root.index : modelData
                        readonly property var hit: root.results[index] ?? null
                        // Its place on the endless line: the turn that is nearest to what shows.
                        readonly property real k: root.wide ? row.pos : row.circle ? index + root.many * Math.round(((row.fold > 0.5 ? row.pos : (row.scroll + row.width / 2) / row.part) - index) / root.many) : index
                        readonly property real n: Math.max(0, 1 - Math.abs(k - row.pos))
                        x: k * row.thin + row.extra * Math.max(0, Math.min(1, k - row.pos)) - row.scroll * (1 - row.fold)
                        width: row.thin + row.extra * n
                        height: row.height
                        // Goes out at the ends of the line.
                        opacity: Math.max(0, Math.min(1, 1 + x / 40, 1 + (row.width - x - width) / 40, width / 40))
                        visible: opacity > 0.01 && width > 2
                        readonly property real before: root.cut(k - row.pos - 0.5)
                        readonly property real after: root.cut(k - row.pos + 0.5)
                        Piece {
                            x: 1
                            width: Math.max(1, parent.width - 2)
                            height: parent.height
                            before: slice.before
                            after: slice.after
                            visible: opacity > 0
                            color: Colors.accent
                            // Risen, the chosen one is marked in the sheet, not here too.
                            opacity: (0.34 * slice.n + (touch.containsMouse ? 0.12 : 0)) * (1 - root.rise)
                        }
                        Cut {
                            x: parent.width - 1
                            width: 2
                            height: parent.height
                            color: Colors.glassSeam
                            opacity: 1 - row.fold
                            tan: slice.after
                        }
                        Mark {
                            hit: slice.hit
                            size: root.px(24 + 6 * slice.n)
                            // Gone at once: the hits of a sheet never show on the line.
                            opacity: root.up ? 0 : 1 - root.rise
                            x: (row.part - size) / 2
                            anchors.verticalCenter: parent.verticalCenter
                        }
                        // Placed by hand: a column would move its second line one frame late.
                        Item {
                            id: words
                            x: (row.part - 2) * (1 - root.rise) + 14 * root.rise
                            height: parent.height
                            width: Math.max(0, parent.width - x - 14 - (about.implicitWidth + 24) * row.fold)
                            opacity: Math.max(0, slice.n * 3 - 2)
                            visible: slice.n > 0.67
                            readonly property bool two: !root.up && name.text !== "" && more.text !== ""
                            Label {
                                id: name
                                use: "title"
                                width: parent.width
                                height: root.px(22)
                                y: (parent.height - height) / 2 - (parent.two ? root.px(9) : 0)
                                visible: text !== "" && !root.up
                                text: slice.hit?.name ?? ""
                                textFormat: Text.PlainText
                                maximumLineCount: 1
                                font.pixelSize: Theme.textLarge
                                color: Colors.glassInk
                            }
                            // Risen: what the sheet does not say about the chosen one.
                            Label {
                                id: more
                                width: parent.width
                                height: root.px(18)
                                y: (parent.height - height) / 2 + (parent.two ? root.px(10) : 0)
                                visible: text !== ""
                                text: slice.hit?.more ?? ""
                                textFormat: Text.PlainText
                                maximumLineCount: 1
                                color: Colors.glassDim
                                font.pixelSize: root.up ? Theme.textBody : Theme.textSmall
                            }
                        }
                        Label {
                            id: about
                            anchors.right: parent.right
                            anchors.rightMargin: 18
                            anchors.verticalCenter: parent.verticalCenter
                            // Seen as a whole or not at all.
                            opacity: root.up && row.fold > 0.9 && slice.n > 0.9 ? 1 : 0
                            text: `${slice.index + 1} of ${root.many}`
                            color: Colors.glassFaint
                            font.pixelSize: root.px(13)
                        }
                        Label {
                            use: "key"
                            visible: root.alt && !root.up && slice.index < 9
                            x: 9
                            y: 3
                            text: slice.index + 1
                            color: Colors.glassBright
                            font.pixelSize: Theme.textSmall
                        }
                        MouseArea {
                            id: touch
                            anchors.fill: parent
                            hoverEnabled: true
                            cursorShape: Qt.PointingHandCursor
                            onClicked: root.run(slice.index)
                        }
                    }
                }
                // Nothing found: the place of the chosen one stays marked.
                Item {
                    visible: !root.many && nothing.text !== ""
                    width: Math.max(row.openWide, nothing.implicitWidth + 48)
                    height: parent.height
                    Cut {
                        x: 1
                        width: parent.width - 2
                        height: parent.height
                        tan: root.cut(0.5)
                        color: Colors.accent
                        opacity: 0.34
                    }
                    Label {
                        id: nothing
                        x: 24
                        anchors.verticalCenter: parent.verticalCenter
                        text: from.mode === "=" || from.mode === ">" ? "" : from.words ? "nothing by that name" : from.mode === "#" ? (from.keeps ? "nothing copied yet" : "install cliphist to keep what you copy") : from.busy ? "" : "nothing here"
                        color: Colors.glassInk
                    }
                }
            }

            // The modes, always in the same places: the sign bright, the word dim.
            Grid {
                id: modes
                x: parent.width - width - 22
                anchors.verticalCenter: parent.verticalCenter
                columns: root.width < root.px(1500) ? 4 : 8
                columnSpacing: 16
                rowSpacing: 4
                Repeater {
                    model: from.modes.concat([["^", "all"]])
                    Item {
                        id: hint
                        required property var modelData
                        readonly property bool on: modelData[0] === "^" ? root.asked : modelData[0] === from.mode
                        width: pair.width
                        height: pair.height
                        Row {
                            id: pair
                            spacing: 5
                            Label {
                                id: sign
                                use: "key"
                                text: hint.modelData[0]
                                color: Colors.glassBright
                                font.pixelSize: root.px(13)
                                // A caret hangs at the top of its line: bring it to the middle of the small letters.
                                transform: Translate {
                                    y: sign.text === "^" ? -(ink.tightBoundingRect.y + ink.tightBoundingRect.height / 2) - letters.xHeight / 2 : 0
                                }
                                TextMetrics {
                                    id: ink
                                    font: sign.font
                                    text: sign.text
                                }
                                FontMetrics {
                                    id: letters
                                    font: sign.font
                                }
                            }
                            Label {
                                text: hint.modelData[1]
                                color: hint.on || press.containsMouse ? Colors.glassInk : Colors.glassFaint
                                font.pixelSize: root.px(13)
                            }
                        }
                        MouseArea {
                            id: press
                            anchors.fill: parent
                            anchors.margins: -6
                            hoverEnabled: true
                            cursorShape: Qt.PointingHandCursor
                            onClicked: {
                                if (hint.modelData[0] === "^")
                                    root.asked = !root.asked;
                                else
                                    field.text = hint.on ? "" : hint.modelData[0];
                                field.forceActiveFocus();
                            }
                        }
                    }
                }
            }
        }
    }
}
