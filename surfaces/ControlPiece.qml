pragma ComponentBehavior: Bound
import QtQuick
import qs.config
import qs.theme
import qs.components

// One piece of the controls. Folded it is an icon as tall as the bar. Open it has one line, always in the same order: the icon,
// a level or some words, a figure at the end; its choices hang below, along the same slant.
Item {
    id: root
    property var panel
    property string name
    property string key
    property string icon
    property string words
    property string figure
    // The bar shows the figure too.
    property bool barred: false
    // It works, or it is on.
    property bool live: false
    property color tone: live ? Colors.glassBright : Colors.glassDim
    property color barTone: Colors.ink
    // A level, 0 to 1; less than 0 without one.
    property real level: -1
    readonly property bool adjusts: level >= 0
    // A press on its icon does something.
    property bool acts: false
    property Component list: null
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
    readonly property bool open: panel.open === name
    onOpenChanged: if (open)
        panel.openPiece = root
    Component.onCompleted: if (open)
        panel.openPiece = root
    readonly property real drop: weight * panel.drop
    // One without a list stays as tall as the bar.
    readonly property real head: Theme.barGroup + (list ? (panel.rowTall - Theme.barGroup) * drop : 0)
    // Half a row at the end of a long list says that there is more.
    readonly property int rowTall: Math.round(panel.rowTall * 0.86)
    readonly property real edge: 6
    property real full: loader.item ? Math.min(loader.height, 8.5 * rowTall, panel.most - panel.rowTall - edge) + edge : 0
    Behavior on full {
        enabled: root.weight === 1 && root.panel.shown === 1
        Glide {}
    }
    x: place.x
    y: panel.high
    width: place.w
    height: head + full * drop

    // The cut stays in one line with the folded neighbours: the sides pass their places at the middle of the bar.
    readonly property real before: panel.names[0] === name ? 0 : Theme.tanChosen
    readonly property real after: panel.names[panel.names.length - 1] === name ? 0 : Theme.tanChosen
    function leftAt(y) {
        return -before * (y - Theme.barGroup / 2);
    }
    function rightAt(y) {
        return width - after * (y - Theme.barGroup / 2);
    }
    Piece {
        x: root.leftAt(root.height / 2)
        width: root.rightAt(root.height / 2) - x
        height: root.height
        before: root.before
        after: root.after
        // Folded it has the tone of the bar; on the solid bar of monocle it is a part of that.
        color: root.panel.bar?.band ? Colors.alpha(Colors.raised, Config.barSolid) : Colors.blend(Colors.bar, Colors.glass, root.weight)
        opacity: Math.min(1, 4 * root.panel.shown)
    }

    // What a row of the list needs: its sides at its own height, and which one is chosen.
    readonly property int letters: panel.letters
    readonly property int fold: panel.fold
    readonly property var chosen: panel.chosen
    readonly property alias rows: loader.item
    function choose(row) {
        panel.chosen = row;
    }
    function depth(item) {
        let y = head + item.height / 2 - view.contentY;
        for (let i = item; i && i !== loader; i = i.parent)
            y += i.y;
        return y;
    }
    function from(item) {
        return leftAt(depth(item)) - view.x;
    }
    function to(item) {
        return rightAt(depth(item)) - view.x;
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
            const press = root.acts && (m.button === Qt.RightButton || !root.adjusts || root.open && m.x < root.fold);
            root.panel.show(root.name);
            if (press)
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
    readonly property real clear: Math.max(0, (weight - 0.35) / 0.65) * panel.shown
    KeyText {
        visible: !root.adjusts && root.clear > 0
        opacity: root.clear
        x: root.fold + 2
        width: count.x - x - 10
        height: root.head
        words: root.words
        key: root.key
        font.pixelSize: root.letters
        color: Colors.glassInk
        litColor: Colors.glassBright
    }
    ControlLine {
        visible: root.adjusts && root.clear > 0
        opacity: root.clear
        x: root.fold + 4
        y: (root.head - height) / 2
        // The figure pushes its end along.
        width: Math.max(0, Math.min(count.x - 14, root.width - root.letters * 3.2) - x)
        value: root.level
        tone: root.live ? Colors.glassBright : Colors.glassFaint
        onMoved: v => root.moved(v)
    }
    // In the bar it stands beside its icon; from there it goes to the end of the piece.
    Label {
        id: count
        readonly property real way: root.barred && root.start ? root.panel.shown : 1
        x: root.panel.mix(sign.x + sign.width + 5, root.width - 14 - width, way)
        height: root.head
        visible: opacity > 0
        opacity: Math.max(root.clear, root.barred && root.start ? 1 - 3 * root.panel.shown : 0, root.barred && root.start ? root.weight : 0)
        text: root.figure
        font.pixelSize: root.panel.mix(Theme.textSmall, root.letters, way)
        color: root.adjusts && !root.live ? Colors.glassDim : root.adjusts || root.barred ? Colors.glassInk : Colors.glassDim
    }

    Flickable {
        id: view
        x: -root.before * root.panel.most
        y: root.head
        width: root.width - x
        height: Math.max(0, root.height - root.head - root.edge * root.drop)
        visible: root.drop > 0
        opacity: root.clear
        contentHeight: loader.height
        clip: true
        interactive: contentHeight > height + 1 && root.weight === 1
        boundsBehavior: Flickable.StopAtBounds
        Loader {
            id: loader
            width: view.width
            active: root.list !== null && root.weight > 0.01
            sourceComponent: root.list
            onLoaded: view.contentY = 0
        }
    }
}
