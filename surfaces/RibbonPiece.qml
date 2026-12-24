pragma ComponentBehavior: Bound
import QtQuick
import qs.config
import qs.theme
import qs.services
import qs.components

// One piece of the ribbon: a slice of the bar that has turned the corner. Folded it has its icon, its name and what it says now;
// open it has its content below that. A level (volume, battery) is a cut in it, at its value.
Lean {
    id: root
    required property string modelData
    required property int index
    property var panel
    readonly property string name: modelData
    readonly property var what: Switches.all[name]
    readonly property bool open: panel.open === name || panel.also.includes(name)
    readonly property real t: panel.shown
    readonly property bool first: index === 0
    readonly property bool last: index === panel.names.length - 1
    readonly property Item body: content.item
    // As tall as it wants to be: its head, its content, and a little room below.
    readonly property bool bare: name === "levels" // the columns are the pieces
    readonly property real head: bare ? 0 : headTop + headTall + 8
    readonly property real natural: head + known + (bare ? 0 : 14)
    // What it was, while the content is not loaded yet.
    property real known: 200
    Binding {
        root.known: root.body?.implicitHeight ?? 0
        when: root.body !== null && root.body.implicitHeight > 0
        restoreMode: Binding.RestoreNone
    }

    readonly property var slot: panel.slot(name)
    readonly property var goal: panel.goals[index] ?? ({
            y: 0,
            h: 0
        })
    property real goalY: goal.y
    property real goalH: goal.h
    Behavior on goalY {
        enabled: root.t === 1
        Unfold {}
    }
    Behavior on goalH {
        enabled: root.t === 1
        Unfold {}
    }
    function mix(a, b) {
        return a + (b - a) * t;
    }
    x: mix(slot.x, panel.start)
    y: mix(panel.high, goalY)
    width: mix(slot.w, panel.wide)
    height: Math.max(1, mix(Theme.barGroup, goalH))
    rise: panel.rise * t
    z: open ? 1 : 0

    // 0 folded, 1 open.
    property real wideOpen: open ? 1 : 0
    Behavior on wideOpen {
        enabled: root.t === 1
        Unfold {}
    }

    // The ground: one piece of glass, or two with the cut of the level between them.
    readonly property bool cuts: what.level !== undefined
    readonly property real cut: cuts ? (1 - wideOpen) * t : 0
    readonly property real level: Math.max(0, Math.min(1, what.level ?? 0))
    readonly property real edge: (60 + (width - 124) * level) * cut
    readonly property bool full: level > 0.97
    readonly property color ground: Colors.blend(panel.band ? Colors.alpha(Colors.bar, 0) : Colors.bar, panel.glass, t)
    Piece {
        x: root.cut > 0.01 ? root.edge + root.panel.gap / 2 : 0
        width: root.width - x
        height: root.height
        before: Theme.tanChosen * (1 - root.t)
        // The last slice of the bar runs off the screen.
        after: before
        radius: root.mix(Theme.radiusCut, Theme.radiusPiece)
        visible: opacity > 0
        opacity: (root.bare ? 1 - root.wideOpen : 1) * (root.full ? 1 - root.cut : 1)
        color: hand.containsMouse && !root.open ? Colors.blend(root.ground, Colors.accent, 0.18) : root.ground
        Behavior on color {
            enabled: root.t === 1
            ColorAnimation {
                duration: Motion.moderate1
            }
        }
    }
    Piece {
        width: root.full ? root.width : root.edge - root.panel.gap / 2
        height: root.height
        radius: Theme.radiusPiece
        visible: root.cut > 0.01 && width > 8
        opacity: root.cut
        color: hand.containsMouse ? Colors.blend(Colors.glassLit, Colors.accent, 0.18) : Colors.glassLit
    }

    MouseArea {
        id: hand
        anchors.fill: parent
        hoverEnabled: !root.open
        enabled: root.t > 0.5
        cursorShape: root.open ? Qt.ArrowCursor : Qt.PointingHandCursor
        onClicked: if (!root.open)
            root.panel.show(root.name)
        onWheel: w => {
            if (root.name === "levels" && !root.open)
                Audio.setVolume(Audio.volume + (w.angleDelta.y > 0 ? 5 : -5));
        }
    }

    // The head. Its middle is that of the piece as far as it shows, or it stands at the top of the open one.
    readonly property real above: first ? panel.past : 0
    readonly property real under: last ? panel.past + (panel.open === name ? 0 : panel.hang) : 0
    // One line, or two where the folded pieces are set that tall.
    readonly property bool low: panel.low
    readonly property real headTall: low ? 22 : 42
    readonly property real headTop: low ? 10 : 18
    readonly property real folded: above + (goalH - above - under - headTall) / 2
    readonly property real headY: folded + ((first ? above + 8 : headTop) - folded) * wideOpen
    readonly property real words: Math.max(0, Math.min(1, (t - 0.4) / 0.6)) * (bare ? 1 - wideOpen : 1)
    Item {
        id: sign
        width: 20
        height: 20
        x: root.mix(root.slot.w > 2 * Theme.barGroup || root.what.figure !== undefined ? Config.barPad : (root.slot.w - width) / 2, 22)
        y: root.mix((Theme.barGroup - height) / 2, root.headY + (root.headTall - height) / 2)
        opacity: root.bare ? 1 - root.wideOpen : 1
        Icon {
            anchors.centerIn: parent
            visible: !(key.visible)
            name: root.what.icon
            size: root.mix(17, 21)
            color: root.t > 0.5 && !root.what.tone ? Colors.glassBright : root.what.tone ?? Colors.ink
        }
        Label {
            id: key
            use: "key"
            anchors.centerIn: parent
            visible: ShellState.altHeld && !!root.what.key
            text: root.what.key ?? ""
            font.pixelSize: root.panel.letters
            color: Colors.glassBright
        }
    }
    Item {
        // The words stand on the side of the cut that has room for them.
        x: root.cuts && root.edge > 62 && root.edge < 200 && !root.open ? root.edge + 22 : 62
        y: root.headY
        width: figure.x - x - 12
        height: root.headTall
        opacity: root.words
        visible: opacity > 0
        Label {
            id: title
            width: Math.min(implicitWidth, parent.width)
            height: root.low ? parent.height : 21
            text: root.what.title ?? root.name
            weight: Font.Bold
            font.pixelSize: root.panel.letters
            color: Colors.glassInk
        }
        Label {
            x: root.low ? title.width + 12 : 0
            y: root.low ? 0 : 21
            width: parent.width - x
            height: root.low ? parent.height : 21
            text: root.what.about ?? ""
            textFormat: Text.PlainText
            maximumLineCount: 1
            font.pixelSize: root.panel.letters
            color: Colors.glassDim
        }
    }
    Label {
        id: figure
        readonly property bool shows: root.what.figure !== undefined && root.what.figure !== ""
        x: root.mix(Config.barPad + 23, root.width - 22 - (shows ? implicitWidth : flip.visible ? flip.width : 0))
        y: root.mix((Theme.barGroup - height) / 2, root.headY + (root.headTall - height) / 2)
        height: 22
        opacity: root.bare ? 1 - root.wideOpen : 1
        text: shows ? root.what.figure : ""
        weight: root.t > 0.5 ? Font.Bold : Font.Normal
        font.pixelSize: root.mix(Theme.textBar, root.panel.letters)
        color: root.what.tone ?? Colors.glassInk
    }
    Flip {
        id: flip
        visible: root.what.flip !== undefined && root.words > 0
        opacity: root.words * (enabled ? 1 : 0.5)
        x: root.width - 22 - width
        y: root.headY + (root.headTall - height) / 2
        enabled: root.what.flip?.can ?? false
        on: root.what.flip?.on ?? false
        onFlipped: root.what.flip.act()
    }

    function reveal(item) {
        if (!item) {
            view.contentY = 0;
            return;
        }
        const y = item.mapToItem(view.contentItem, 0, 0).y;
        view.contentY = Math.max(0, Math.min(Math.max(0, view.contentHeight - view.height), Math.max(y + item.height - view.height, Math.min(view.contentY, y))));
    }
    Flickable {
        id: view
        readonly property real side: root.bare ? 0 : 12
        x: side
        y: root.bare ? root.above : root.headY + root.headTall + 8
        width: root.width - 2 * side
        height: Math.max(0, root.height - y - (root.bare ? 0 : 12) - root.under)
        contentHeight: root.bare ? height : root.body?.implicitHeight ?? 0
        clip: contentHeight > height + 1
        interactive: clip && root.open
        boundsBehavior: Flickable.StopAtBounds
        opacity: Math.max(0, 2 * root.wideOpen - 1) * Math.max(0, 2 * root.t - 1)
        visible: opacity > 0
        enabled: root.open
        Behavior on contentY {
            enabled: !view.moving
            Glide {}
        }
        Loader {
            id: content
            width: view.width
            active: root.open || root.wideOpen > 0.01
            sourceComponent: ({
                    network: networkC,
                    bluetooth: bluetoothC,
                    levels: levelsC,
                    battery: batteryC,
                    switches: switchesC,
                    notifications: messagesC,
                    power: powerC,
                    tray: trayC,
                    authix: codesC
                })[root.name] ?? null
        }
    }
    // More than fits: a slim bar beside it.
    Rail {
        x: root.width - 11
        y: view.y
        height: view.height
        visible: view.clip && view.visible
        opacity: view.opacity
        slant: 0
        share: view.height / Math.max(1, view.contentHeight)
        at: view.contentY / Math.max(1, view.contentHeight - view.height)
        onAsked: at => view.contentY = at * (view.contentHeight - view.height)
    }
    // The keys come back from a field.
    function keysBack() {
        panel.parent.forceActiveFocus();
    }
    Component {
        id: networkC
        RibbonNetwork {
            panel: root.panel
            onDone: root.keysBack()
        }
    }
    Component {
        id: bluetoothC
        RibbonBluetooth {
            panel: root.panel
        }
    }
    Component {
        id: levelsC
        RibbonLevels {
            panel: root.panel
            height: view.height
        }
    }
    Component {
        id: batteryC
        RibbonBattery {
            panel: root.panel
        }
    }
    Component {
        id: switchesC
        RibbonSwitches {
            panel: root.panel
        }
    }
    Component {
        id: messagesC
        RibbonMessages {
            panel: root.panel
        }
    }
    Component {
        id: powerC
        RibbonPower {
            panel: root.panel
        }
    }
    Component {
        id: trayC
        RibbonTray {
            panel: root.panel
        }
    }
    Component {
        id: codesC
        AuthixPage {
            panel: root.panel
            onDone: root.keysBack()
        }
    }
}
