pragma ComponentBehavior: Bound
import QtQuick
import qs.config
import qs.theme
import qs.components

// One piece of the controls: an icon as tall as the bar. Open, its body hangs from it: a level as wide as the icon, or a wide
// list with a name in the first line. Both sides of what is open are alike: slanted between two neighbours, along their cuts,
// and straight at an end of the row.
Item {
    id: root
    property var panel
    property string name
    property string key
    property string icon
    // The first line of a wide piece, and a figure at its end.
    property string words
    property string figure
    // What the bar shows beside the icon.
    property string barFigure
    // It works, or it is on.
    property bool live: false
    property color tone: live ? Colors.glassBright : Colors.glassDim
    property color barTone: Colors.ink
    // A level, 0 to 1; less than 0 without one.
    property real level: -1
    readonly property bool adjusts: level >= 0
    // A press on its icon does something.
    property bool acts: false
    property Component body: null
    signal used
    signal moved(real percent)
    function adjusted(step) {
        moved(100 * level + 5 * step);
    }

    readonly property var place: panel.places[name] ?? {
        x: 0,
        w: 0
    }
    readonly property var start: panel.starts[name] ?? null
    readonly property real weight: panel.weight(name)
    readonly property real broad: panel.broad(name)
    // How wide it wants to be; it keeps that while its body goes.
    readonly property real wish: loader.item?.wish ?? 0
    onWishChanged: if (wish > 0)
        panel.wishes = Object.assign({}, panel.wishes, {
            [name]: wish
        })
    readonly property bool open: panel.open === name
    onOpenChanged: if (open)
        panel.openPiece = root
    Component.onCompleted: if (open)
        panel.openPiece = root
    readonly property real drop: body ? weight * panel.drop : 0
    readonly property real head: Theme.barGroup + (panel.rowTall - Theme.barGroup) * broad * panel.drop
    // Half a row at the end of a long list says that there is more.
    readonly property int rowTall: Math.round(panel.rowTall * 0.86)
    readonly property real edge: 6 * broad
    readonly property real need: loader.item?.height ?? 0
    property real full: Math.min(need, panel.lists.includes(name) ? 8.5 * rowTall : need, panel.most - panel.rowTall - 6) + edge
    Behavior on full {
        // A list that gets longer glides; what grows with the piece does so already.
        enabled: root.panel.turn === 1 && root.panel.shown === 1
        Glide {}
    }
    x: place.x
    y: panel.high
    width: place.w
    height: head + full * drop

    readonly property int nth: panel.names.indexOf(name)
    function cut(i) {
        const all = panel.names, last = all.length - 1;
        if (i < 0 || i >= last)
            return 0;
        // The cut beside an open end stands straight with it.
        return Theme.tanChosen * (1 - Math.max(i === 0 ? panel.weight(all[0]) : 0, i === last - 1 ? panel.weight(all[last]) : 0));
    }
    readonly property real before: cut(nth - 1)
    readonly property real after: cut(nth)
    // How far a side has gone at a height: the cuts go on in one line below the bar.
    function lean(tan, y) {
        return -tan * (y - Theme.barGroup / 2);
    }
    // The middle of a part of the body, from the top of the piece, and its sides there. The body begins `room` left of the piece.
    function depth(item) {
        let y = head + item.height / 2 - view.contentY;
        for (let i = item; i && i !== loader; i = i.parent)
            y += i.y;
        return y;
    }
    readonly property real room: Math.ceil(Theme.tanChosen * panel.most)
    function from(item) {
        return room + lean(before, depth(item));
    }
    function to(item) {
        return room + width + lean(after, depth(item));
    }
    Piece {
        x: root.lean(root.before, root.height / 2)
        width: root.width + root.lean(root.after, root.height / 2) - x
        height: parent.height
        before: root.before
        after: root.after
        // Folded it has the tone of the bar; on the solid bar of monocle it is a part of that.
        color: root.panel.bar?.band ? Colors.alpha(Colors.raised, Config.barSolid) : Colors.blend(Colors.bar, Colors.glass, root.weight)
        opacity: Math.min(1, 4 * root.panel.shown)
    }
    // The keys are on this switch.
    Piece {
        x: 4
        y: 4
        width: parent.width - 8
        height: Theme.barGroup - 8
        radius: Math.max(0, Theme.radiusPiece - 4)
        before: root.before
        after: root.after
        color: Colors.glassChosen
        visible: root.panel.at === root.name && !root.open
    }

    // What a row of the body needs.
    readonly property int letters: panel.letters
    readonly property int fold: panel.fold
    readonly property var chosen: panel.chosen
    readonly property alias rows: loader.item
    function choose(row) {
        panel.at = name;
        panel.chosen = row;
    }
    function reveal(item) {
        if (!item) {
            view.contentY = 0;
            return;
        }
        const y = item.mapToItem(view.contentItem, 0, 0).y;
        view.contentY = Math.max(0, Math.min(Math.max(0, view.contentHeight - view.height), Math.max(y + item.height - view.height, Math.min(view.contentY, y))));
    }

    MouseArea {
        id: over
        width: root.width
        height: root.head
        hoverEnabled: true
        acceptedButtons: Qt.LeftButton | Qt.RightButton
        cursorShape: Qt.PointingHandCursor
        onClicked: m => {
            if (!root.body || m.button === Qt.RightButton) {
                if (root.acts)
                    root.used();
            } else if (!root.open)
                root.panel.show(root.name);
            else if (m.x > root.fold && root.panel.more)
                root.panel.grow(false);
            else if (root.acts)
                root.used();
        }
        onWheel: w => {
            if (root.adjusts)
                root.adjusted(w.angleDelta.y > 0 ? 1 : -1);
        }
    }
    Icon {
        id: sign
        x: root.panel.mix(root.start?.at ?? root.fold / 2, root.fold / 2, root.panel.shown) - width / 2
        y: (root.head - height) / 2
        visible: !mark.visible
        name: root.icon
        color: Colors.mix(root.barTone, over.containsMouse && !root.live ? Colors.glassInk : root.tone, root.panel.shown)
        opacity: root.start ? 1 : root.panel.shown
    }
    // While alt is held each piece shows its key in the place of its icon.
    Label {
        id: mark
        visible: ShellState.altHeld
        width: root.fold
        height: root.head
        horizontalAlignment: Text.AlignHCenter
        use: "key"
        text: root.key
        font.pixelSize: root.letters
        color: Colors.glassBright
    }
    // It goes with its icon until the piece has its own.
    Label {
        x: sign.x + sign.width + 5
        height: root.head
        visible: opacity > 0
        opacity: root.start ? 1 - 3 * root.panel.shown : 0
        text: root.barFigure
        font.pixelSize: Theme.textSmall
        color: root.barTone
    }
    readonly property real clear: Math.max(0, (broad - 0.35) / 0.65) * panel.shown
    KeyText {
        visible: root.clear > 0
        opacity: root.clear
        x: root.fold + 2
        width: count.x - x - 10
        height: root.head
        words: root.words
        key: root.key
        // Not in the name of a program.
        light: !root.chosen?.tall
        font.pixelSize: root.letters
        color: Colors.glassInk
        litColor: Colors.glassBright
    }
    Row {
        id: count
        x: root.width - 14 - width
        height: root.head
        opacity: root.name === "record" ? root.panel.shown : root.clear
        visible: opacity > 0
        Label {
            height: parent.height
            visible: text !== ""
            text: root.figure
            font.pixelSize: root.letters
            color: Colors.glassDim
        }
        // Back to the column.
        Icon {
            visible: root.adjusts
            anchors.verticalCenter: parent.verticalCenter
            name: "chevron-down"
            size: 16
            rotation: 180
            color: Colors.glassDim
        }
    }

    Flickable {
        id: view
        x: -root.room
        y: root.head
        width: root.width + root.room
        height: Math.max(0, root.height - root.head - root.edge * root.drop)
        visible: root.drop > 0
        opacity: Math.max(0, (root.weight - 0.35) / 0.65) * root.panel.shown
        contentHeight: loader.height
        clip: true
        interactive: contentHeight > height + 1 && root.panel.turn === 1
        boundsBehavior: Flickable.StopAtBounds
        Loader {
            id: loader
            width: view.width
            active: root.body !== null && root.weight > 0.01
            sourceComponent: root.body
            onLoaded: view.contentY = 0
        }
    }
}
