import QtQuick
import qs.config
import qs.theme
import qs.services
import qs.components

// The line of the launcher and the sheet above it. The first character picks the source (Config.launcherModes):
// apps (none), @ windows, > run, = sums, : symbols, ? keys, # clipboard, ! actions of the shell. ^ or up lifts
// all apps. Enter runs the chosen one, alt with a digit one of the first nine, ctrl o or a right click shows what else it can do.
Item {
    id: root
    property alias query: field.text
    readonly property alias mode: from.mode
    property color glass: Colors.glass
    // How far it is in, 0 to 1.
    property real open: 1
    function px(size) {
        return Math.round(size * Config.textScale);
    }

    readonly property real tall: px(Config.launcherHeight)
    // One size for all words of the line and the sheet: color and weight tell them apart.
    readonly property int letters: px(Config.launcherText)
    // Three places with fixed ends: the typed words, the hits, the modes. Nothing typed: only a slash.
    readonly property bool typing: query !== ""
    readonly property real typeTo: !typing ? from.title ? px(300) : px(58) : from.mode === ">" ? hintsAt - px(260) : from.mode === "=" ? px(420) : px(280)
    property real typeWide: typeTo
    Behavior on typeWide {
        Glide {}
    }
    readonly property real hintsAt: width - modes.width - 48
    property bool alt: false
    // How far it comes up from its foot, once it is there, and where the large picture is.
    readonly property real reach: tall + (up ? sheet.implicitHeight + gap : 0)
    readonly property rect peek: shot.visible && up ? Qt.rect(shot.x, height - reach - gap - shot.height, shot.width, shot.height) : Qt.rect(0, 0, 0, 0)

    // Counts on past the ends, so the line can turn as a circle.
    property int at: 0
    // The same, and between two hits while the line is scrolled.
    property real lead: 0
    function put(place) {
        lead = place;
        at = Math.round(place);
    }
    readonly property var results: from.results
    readonly property int many: results.length
    readonly property int index: many ? ((at % many) + many) % many : 0
    readonly property var hit: results[index] ?? null

    // The sheet above the line. The apps rise when asked, the modes with long words by themselves.
    property bool asked: false
    readonly property bool wide: from.title !== "" || from.mode !== "" && !">=".includes(from.mode)
    readonly property bool up: many > 0 && (wide || asked && !from.mode)
    property real rise: up ? 1 : 0
    Behavior on rise {
        Glide {}
    }
    property real sheetTall: up ? sheet.implicitHeight : 0
    Behavior on sheetTall {
        Glide {}
    }

    function home() {
        put(0);
        row.home();
        sheet.home();
    }
    onQueryChanged: home()
    function go(i) {
        put(at + i - index);
    }
    function move(by) {
        if (many)
            row.circle && !up ? put(at + by) : go(((index + by) % many + many) % many);
    }
    // In the sheet up and down stay in a lane and turn at its ends; down from the lowest app lowers the sheet.
    function higher() {
        const n = sheet.rows, low = index - index % n;
        if (!up)
            asked = !from.mode;
        else
            go(index > low ? index - 1 : Math.min(many, low + n) - 1);
    }
    function lower() {
        const n = sheet.rows, low = index - index % n;
        if (up && index + 1 < Math.min(many, low + n))
            go(index + 1);
        else if (up && wide)
            go(low);
        else
            asked = false;
    }
    // To another lane, in the same row. It stops at the last one, and goes round from there.
    function aside(by) {
        const n = sheet.rows, end = sheet.lanes - 1, lane = Math.floor(index / n);
        const to = lane === (by > 0 ? end : 0) ? end - lane : Math.max(0, Math.min(end, lane + by));
        go(Math.min(many - 1, to * n + index % n));
    }
    function run(i) {
        const hit = results[i];
        if (!hit)
            return;
        if (hit.stays) {
            hit.run();
            if (from.acting)
                back();
            return;
        }
        // Before: what the hit opens must not be closed again.
        ShellState.close();
        hit.run();
    }
    // The list turns into what can be done with a hit, and back to where it was.
    property var before: null
    function act(i) {
        const hit = results[i];
        if (!hit?.acts || from.acting)
            return;
        before = {
            query,
            index: i
        };
        from.acting = hit;
        field.text = "";
        home();
    }
    function back() {
        from.acting = null;
        field.text = before.query;
        home();
        go(Math.min(before.index, Math.max(0, many - 1)));
    }
    // A copied thing is kept; anything else goes to the desktop as a shortcut, or away from it.
    function pin() {
        if (hit?.keep) {
            hit.keep();
            return;
        }
        if (!hit?.open)
            return;
        Shortcuts.toggle(hit.open, ShellState.focusedScreen ?? Widgets.screens[0]);
        ShellState.tell("app-window", hit.name || query.slice(1).trim(), Shortcuts.has(hit.open) ? Tr.t("shortcut.added") : Tr.t("shortcut.removed"));
    }
    // The rest of the best name, when it starts with what was typed: tab writes it. The chosen piece beside it says the name.
    readonly property string rest: {
        const name = hit?.name ?? "";
        return !from.mode && !from.title && query && name.toLowerCase().startsWith(query.toLowerCase()) ? name.slice(query.length) : "";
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

    // Round pieces of quiet, dark glass with gaps between them, from one side of the screen to the other: the
    // typed words, each hit, the modes, and above them the columns of the sheet. All cuts have one slant. The first and the last run out of the screen.
    readonly property real gap: Config.pieceGap
    readonly property real past: Theme.radiusPiece + root.tall
    Item {
        id: ground
        width: parent.width
        height: root.tall + root.sheetTall + root.gap
        y: parent.height - height * root.open + Config.launcherGap * (1 - root.open)
        MouseArea {
            anchors.fill: parent
        }
        // It follows the wheel or the fingers, and when they let go it glides to the nearest one.
        property real turned: 0
        // `px`: how far the fingers went, 0 for a wheel; `turn`: the same in notches.
        function scroll(px, turn) {
            const by = -(px ? px / (root.up ? sheet.wide : row.part) : turn / 120);
            if (root.up && sheet.more) {
                sheet.show(sheet.first + (px ? by : by * sheet.joint));
            } else if (root.up) {
                turned += by;
                const n = Math.trunc(turned);
                turned -= n;
                if (n)
                    root.aside(n);
            } else if (root.many) {
                const start = root.at - root.index, to = root.lead + by;
                root.put(row.circle ? to : Math.max(start, Math.min(start + root.many - 1, to)));
            }
        }
        function settle() {
            turned = 0;
            root.lead = root.at;
            if (root.up)
                sheet.settle();
        }
        WheelHandler {
            acceptedDevices: PointerDevice.Mouse | PointerDevice.TouchPad
            onWheel: w => {
                if (Math.abs(w.angleDelta.y) >= Math.abs(w.angleDelta.x))
                    ground.scroll(w.phase !== Qt.NoScrollPhase ? w.pixelDelta.y : 0, w.angleDelta.y);
            }
            onActiveChanged: if (!active)
                ground.settle()
        }
        WheelHandler {
            orientation: Qt.Horizontal
            acceptedDevices: PointerDevice.Mouse | PointerDevice.TouchPad
            onWheel: w => {
                if (Math.abs(w.angleDelta.x) > Math.abs(w.angleDelta.y))
                    ground.scroll(w.phase !== Qt.NoScrollPhase ? w.pixelDelta.x : 0, w.angleDelta.x);
            }
            onActiveChanged: if (!active)
                ground.settle()
        }
        Swipe {
            onMoved: (dx, dy) => ground.scroll(Math.abs(dx) >= Math.abs(dy) ? dx : dy, 0)
            onEnded: ground.settle()
        }

        // Shale blurs only below what is drawn: without this the windows show sharp in the gaps between the pieces.
        Rectangle {
            y: sheet.visible ? sheet.y : line.y
            width: parent.width
            height: parent.height - y
            color: Colors.veil
            opacity: 0.02
        }
        LauncherSheet {
            id: sheet
            width: parent.width
            height: root.sheetTall
            y: parent.height - root.tall - root.gap - height
            visible: root.rise > 0.01
            opacity: root.rise
            results: root.results
            index: root.index
            mode: from.mode
            alt: root.alt
            glass: root.glass
            shown: shot.visible
            columns: Math.max(1, Math.round(({
                    "@": 3,
                    "?": 4,
                    "#": 3,
                    ":": 24,
                    " ": 4,
                    "!": 6,
                    "+": 4
                }[from.acting ? " " : from.mode] ?? (from.plugin ? from.plugin.columns ?? 3 : 7)) * Math.min(1.5, width / 1884)))
            onPicked: i => root.run(i)
            onAsked: i => root.act(i)
            onChosen: i => root.go(i)
        }
        // The chosen picture, large, above its lane.
        CutPicture {
            id: shot
            readonly property string clip: root.hit?.clip ?? ""
            readonly property real most: root.px(Config.launcherPreview)
            x: Math.max(18, Math.min(root.width - width - 18, sheet.laneX(Math.floor(root.index / sheet.rows))))
            y: sheet.y - height - root.gap
            height: Math.min(most, root.height - root.tall - root.sheetTall - 80)
            width: Math.max(0.6 * height, Math.min(2.2 * height, height * (shape || 1.6)))
            before: Theme.tanChosen
            visible: there && opacity > 0 && height > 20
            opacity: root.rise * root.open
            source: height < 20 ? "" : clip ? copy.there ? "file://" + copy.file : "" : root.hit?.picture ? "file://" + root.hit.picture : ""
            Mark {
                id: copy
                opacity: 0
                hit: parent.clip ? root.hit : null
            }
        }
        Item {
            id: line
            y: parent.height - root.tall
            width: parent.width
            height: root.tall

            Piece {
                x: -root.past
                width: root.past + root.typeWide - root.gap / 2
                height: parent.height
                color: root.glass
                before: Theme.tanChosen
            }
            Label {
                use: "typed"
                x: 24
                anchors.verticalCenter: parent.verticalCenter
                text: "/"
                color: Colors.glassBright
                font.pixelSize: root.letters
                visible: !root.typing && !from.title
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
                    font.pixelSize: root.letters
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
                            text ? text = "" : from.acting ? root.back() : root.asked ? root.asked = false : ShellState.close();
                        else if (alt && k >= Qt.Key_1 && k <= Qt.Key_9)
                            root.run(k - Qt.Key_1);
                        else if (k === Qt.Key_Return || k === Qt.Key_Enter)
                            root.run(root.index);
                        else if (ctrl && k === Qt.Key_D)
                            root.pin();
                        else if (ctrl && k === Qt.Key_O || k === Qt.Key_Menu)
                            root.act(root.index);
                        else if (k === Qt.Key_Backspace && !text && from.acting)
                            root.back();
                        else if (k === Qt.Key_Tab && root.rest)
                            text += root.rest;
                        else if (root.up && !ctrl && (k === Qt.Key_Right || k === Qt.Key_Left))
                            root.aside(k === Qt.Key_Right ? 1 : -1);
                        else if (k === Qt.Key_Tab || ctrl && (k === Qt.Key_J || k === Qt.Key_N) || k === Qt.Key_Right && !ctrl)
                            root.move(1);
                        else if (k === Qt.Key_Backtab || ctrl && (k === Qt.Key_K || k === Qt.Key_P) || k === Qt.Key_Left && !ctrl)
                            root.move(-1);
                        else if (k === Qt.Key_Up)
                            root.higher();
                        else if (k === Qt.Key_Down)
                            root.lower();
                        else if (k === Qt.Key_PageDown || k === Qt.Key_PageUp)
                            root.up ? root.aside(k === Qt.Key_PageDown ? sheet.columns : -sheet.columns) : root.move(k === Qt.Key_PageDown ? 8 : -8);
                        else
                            event.accepted = false;
                    }
                }
                Label {
                    x: 4
                    anchors.verticalCenter: parent.verticalCenter
                    width: parent.width - 4
                    visible: !root.typing
                    text: from.title
                    color: Colors.glassDim
                    font.pixelSize: root.letters
                }
            }
            // The hits: folded to their icons, the chosen one open. More than fit go round in a circle.
            Item {
                id: row
                x: root.typeWide
                width: Math.max(0, root.hintsAt - root.typeWide)
                height: parent.height
                readonly property real part: root.px(60)
                // The chosen one takes what is left over, so a line that is full ends with a whole piece.
                readonly property real room: root.hintsAt - root.typeTo
                readonly property real least: root.px(from.mode === "=" ? 420 : 240)
                readonly property real openWide: least + (from.mode ? 0 : Math.max(0, room - least) % part)
                readonly property bool circle: root.many * part > root.hintsAt - root.px(58) + part
                property bool slide: true
                readonly property real pos: place.value
                Follow {
                    id: place
                    goal: root.lead
                    // Risen, the words of the chosen one change in place.
                    slide: row.slide && !root.up
                }
                property real fold: root.up ? 1 : 0
                Behavior on fold {
                    Glide {}
                }
                readonly property real thin: part * (1 - fold)
                readonly property real extra: (openWide - part) * (1 - fold) + width * fold
                // Keeps the chosen one in view, with a neighbor on each side.
                property real aim: 0
                readonly property real scroll: shift.value
                Follow {
                    id: shift
                    goal: row.aim
                    slide: row.slide
                    near: 0.2
                }
                function follow() {
                    const here = root.lead * part;
                    const s = Math.max(here + openWide + part - room, Math.min(aim, here - part));
                    aim = circle ? s : Math.max(0, Math.min(s, root.many * part + openWide - part - room));
                }
                function home() {
                    slide = false;
                    aim = 0;
                    slide = true;
                }
                Connections {
                    target: root
                    function onLeadChanged() {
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
                        Piece {
                            x: root.gap / 2
                            width: Math.max(1, parent.width - root.gap)
                            height: parent.height
                            before: Theme.tanChosen
                            // Risen, the chosen one is marked in the sheet, not here too.
                            color: Colors.blend(root.glass, Colors.glassChosen, slice.n * (1 - root.rise))
                        }
                        Piece {
                            x: root.gap / 2
                            width: Math.max(1, parent.width - root.gap)
                            height: parent.height
                            before: Theme.tanChosen
                            color: Colors.accent
                            opacity: 0.14 * (1 - root.rise)
                            visible: touch.containsMouse && slice.n < 0.5
                        }
                        Mark {
                            hit: slice.hit
                            size: Math.min(root.px(24 + 6 * slice.n), root.tall - 14)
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
                            // One line of words, or two where the line is set that tall.
                            readonly property bool flat: root.tall < 3.4 * root.letters
                            Label {
                                id: name
                                use: "title"
                                // Not implicitWidth: that one follows the width of an elided text.
                                reserve: text
                                horizontalAlignment: Text.AlignLeft
                                width: parent.two && parent.flat ? Math.min(reserved, parent.width) : parent.width
                                height: Math.round(root.letters * 1.4)
                                y: (parent.height - height) / 2 - (parent.two && !parent.flat ? root.letters * 0.68 : 0)
                                visible: text !== "" && !root.up
                                text: slice.hit?.name ?? ""
                                textFormat: Text.PlainText
                                maximumLineCount: 1
                                font.pixelSize: root.letters
                                color: Colors.glassInk
                            }
                            // Risen: what the sheet does not say about the chosen one.
                            Label {
                                id: more
                                x: parent.two && parent.flat ? name.width + 12 : 0
                                width: Math.max(0, parent.width - x)
                                height: Math.round(root.letters * 1.4)
                                y: (parent.height - height) / 2 + (parent.two && !parent.flat ? root.letters * 0.68 : 0)
                                visible: text !== ""
                                // The name again only where its row cuts it.
                                text: root.up && slice.hit?.name && sheet.clipped ? slice.hit.name : slice.hit?.more ?? ""
                                textFormat: Text.PlainText
                                maximumLineCount: 1
                                color: root.up ? Colors.glassDim : Colors.alpha(Colors.glassInk, 0.82)
                                font.pixelSize: root.letters
                            }
                        }
                        Label {
                            id: about
                            anchors.right: parent.right
                            anchors.rightMargin: 18
                            anchors.verticalCenter: parent.verticalCenter
                            // Seen as a whole or not at all.
                            opacity: root.up && row.fold > 0.9 && slice.n > 0.9 ? 1 : 0
                            text: Tr.t("count.of", {
                                n: slice.index + 1,
                                all: root.many
                            })
                            color: Colors.glassFaint
                            font.pixelSize: root.letters
                        }
                        Label {
                            use: "key"
                            visible: root.alt && !root.up && slice.index < 9
                            x: 9
                            y: 3
                            text: slice.index + 1
                            color: Colors.glassBright
                            font.pixelSize: root.letters
                        }
                        MouseArea {
                            id: touch
                            anchors.fill: parent
                            hoverEnabled: true
                            cursorShape: Qt.PointingHandCursor
                            acceptedButtons: Qt.LeftButton | Qt.RightButton
                            onClicked: m => m.button === Qt.RightButton ? root.act(slice.index) : root.run(slice.index)
                        }
                    }
                }
                // Behind a few hits, or none, the line goes on.
                Piece {
                    readonly property real from: root.many ? (root.many - 1) * row.thin + row.thin + row.extra - row.scroll * (1 - row.fold) : nothing.text !== "" ? nothing.parent.width : 0
                    x: from + root.gap / 2
                    width: row.width - from - root.gap
                    height: parent.height
                    visible: !row.circle && width > root.px(20)
                    before: Theme.tanChosen
                    color: root.glass
                }
                // Nothing found: the place of the chosen one stays marked.
                Item {
                    visible: !root.many && nothing.text !== ""
                    width: Math.max(row.openWide, nothing.implicitWidth + 48)
                    height: parent.height
                    Piece {
                        x: root.gap / 2
                        width: parent.width - root.gap
                        height: parent.height
                        before: Theme.tanChosen
                        color: Colors.glassChosen
                    }
                    Label {
                        id: nothing
                        x: 24
                        anchors.verticalCenter: parent.verticalCenter
                        text: from.mode === "=" || from.mode === ">" ? "" : from.words ? Tr.t("find.none") : from.mode === "#" ? (from.keeps ? Tr.t("launcher.noClips") : Tr.t("launcher.noCliphist")) : from.busy ? "" : Tr.t("launcher.empty")
                        color: Colors.glassInk
                    }
                }
            }

            Piece {
                x: root.hintsAt + root.gap / 2
                width: root.width - x + root.past
                height: parent.height
                before: Theme.tanChosen
                color: root.glass
            }
            // The modes, always in the same places: the sign bright, the word dim.
            Grid {
                id: modes
                x: parent.width - width - 22
                anchors.verticalCenter: parent.verticalCenter
                columns: root.width < root.px(1700) && !from.title ? Math.ceil(all.length / 2) : all.length
                readonly property var all: from.title ? [["enter", from.acting ? Tr.t("launcher.do") : Tr.t("launcher.addOff")], ["esc", from.acting ? Tr.t("launcher.back") : Tr.t("launcher.done")]] : from.modes.concat([["^", Tr.t("launcher.all")], ["ctrl o", Tr.t("launcher.more")]])
                columnSpacing: 16
                rowSpacing: 4
                Repeater {
                    model: modes.all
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
                                // Typed, it stands at the other end of the line.
                                opacity: hint.on && root.typing ? 0 : 1
                                color: Colors.glassBright
                                font.pixelSize: root.letters
                                // A caret hangs at the top of its line: bring it to the middle of the small letters.
                                transform: Translate {
                                    y: sign.text === "^" ? -(ink.tightBoundingRect.y + ink.tightBoundingRect.height / 2) - small.xHeight / 2 : 0
                                }
                                TextMetrics {
                                    id: ink
                                    font: sign.font
                                    text: sign.text
                                }
                                FontMetrics {
                                    id: small
                                    font: sign.font
                                }
                            }
                            Label {
                                text: hint.modelData[1]
                                color: hint.on || press.containsMouse ? Colors.glassInk : Colors.glassFaint
                                font.pixelSize: root.letters
                            }
                        }
                        MouseArea {
                            id: press
                            anchors.fill: parent
                            anchors.margins: -6
                            hoverEnabled: true
                            cursorShape: Qt.PointingHandCursor
                            onClicked: {
                                const sign = hint.modelData[0];
                                if (sign === "enter")
                                    root.run(root.index);
                                else if (sign === "esc")
                                    from.acting ? root.back() : ShellState.close();
                                else if (sign === "ctrl o")
                                    root.act(root.index);
                                else if (sign === "^")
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
