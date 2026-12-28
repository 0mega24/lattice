pragma ComponentBehavior: Bound
import QtQuick
import qs.config
import qs.theme
import qs.services
import qs.components

// One piece of the ribbon: a slice of the bar that has turned the corner. Folded it has its icon, its name and what it says now;
// open it has its content below that.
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
    // The slice of the bar above a piece that is open alone has the icon and the figure. With all pieces open the switch for do not
    // disturb is one of them, and says it.
    readonly property bool hangs: panel.alone
    readonly property bool plain: name === "notifications" && !hangs && Config.doNotDisturb
    // As tall as it wants to be: its head, its content, and a little room below.
    // The columns of the levels are pieces themselves: alone they stand on no ground, in the ribbon below a head of their own, which folds them.
    readonly property bool levels: name === "levels"
    readonly property bool bare: levels && hangs
    readonly property bool capped: levels && !hangs
    readonly property real head: bare ? 0 : capped ? panel.foldTall + panel.gap : headTop + headTall + 8
    readonly property real natural: head + known + (levels ? 0 : 14)
    // What it was, while the content is not loaded: not what it says as it goes, or the plan would open it again.
    property real known: 200
    readonly property real asks: body?.implicitHeight ?? 0
    function learn() {
        if (body && open)
            known = asks;
    }
    onAsksChanged: learn()
    onBodyChanged: learn()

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
    height: Math.max(1, mix(panel.alone ? 1 : Theme.barGroup, goalH))
    rise: panel.rise * t
    z: open ? 1 : 0

    // 0 folded, 1 open.
    property real wideOpen: open ? 1 : 0
    Behavior on wideOpen {
        enabled: root.t === 1
        Unfold {}
    }

    readonly property color ground: Colors.blend(panel.band ? Colors.alpha(Colors.bar, 0) : Colors.bar, panel.glass, t)
    Piece {
        width: root.width
        height: root.capped ? root.height + (Math.min(root.height, root.above + root.panel.foldTall) - root.height) * root.wideOpen : root.height
        before: root.panel.alone ? root.panel.side : Theme.tanChosen * (1 - root.t)
        // The last slice of the bar runs off the screen.
        after: before
        radius: root.mix(Theme.radiusCut, Theme.radiusPiece)
        visible: opacity > 0
        opacity: root.bare ? 1 - root.wideOpen : 1
        color: hand.containsMouse && !root.open ? Colors.blend(root.ground, Colors.accent, 0.18) : root.ground
        Behavior on color {
            enabled: root.t === 1
            Tint {}
        }
    }
    MouseArea {
        id: hand
        anchors.fill: parent
        hoverEnabled: true
        enabled: root.t > 0.5
        // The head opens the piece and folds it again.
        readonly property bool heads: !root.open || !root.bare && mouseY < view.y
        cursorShape: heads ? Qt.PointingHandCursor : Qt.ArrowCursor
        onClicked: if (heads)
            root.panel.toggle(root.name)
        onWheel: w => {
            if (root.name === "levels" && !root.open)
                Audio.setVolume(Audio.volume + (w.angleDelta.y > 0 ? 5 : -5));
        }
    }

    // The head. Its middle is that of the piece as far as it shows, or it stands at the top of the open one.
    readonly property real above: first ? panel.past : 0
    readonly property real under: last && !panel.alone ? panel.plan.tail + panel.plan.under : 0
    // One line, or two where the folded pieces are set that tall.
    readonly property bool low: panel.low
    readonly property real headTall: low ? 22 : 42
    readonly property real headTop: low ? 10 : 18
    readonly property real folded: above + (goalH - above - under - headTall) / 2
    readonly property real headY: folded + ((first ? above + 8 : headTop) - folded) * wideOpen
    // How far what is at `y` stands to the right, in a piece whose sides lean.
    function aside(y) {
        return panel.side * (goalH / 2 - y);
    }
    readonly property real headX: aside(headY + headTall / 2)
    readonly property real words: Math.max(0, Math.min(1, (t - 0.4) / 0.6)) * (bare ? 1 - wideOpen : 1)
    Item {
        id: sign
        width: 20
        height: 20
        x: root.mix((root.slot.at ?? 0) + (Theme.barIcon - width) / 2, 26 + root.headX)
        y: root.mix((Theme.barGroup - height) / 2, root.headY + (root.headTall - height) / 2)
        opacity: root.bare ? 1 - root.wideOpen : root.hangs && !ShellState.altHeld ? 0 : 1
        Icon {
            anchors.centerIn: parent
            visible: !(key.visible)
            name: root.plain ? "bell" : root.what.icon
            size: root.mix(Theme.barIcon, 21)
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
        x: (root.hangs ? 26 : 60) + root.headX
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
            // Folded what there is to say; open the content says that, and here is only what the rows do not have.
            text: root.open ? root.name === "battery" ? root.what.about : root.body?.said ?? "" : root.plain && Notifs.count === 0 ? Tr.t("ribbon.notifications.none") : root.what.about ?? ""
            textFormat: Text.PlainText
            maximumLineCount: 1
            font.pixelSize: root.panel.letters
            color: Colors.glassDim
        }
    }
    Label {
        id: figure
        readonly property bool shows: root.what.figure !== undefined && root.what.figure !== ""
        x: root.mix((root.slot.at ?? 0) + Theme.barIcon + Theme.barSpace, root.width - 22 + root.headX - (shows ? implicitWidth : flip.visible ? flip.width : 0))
        y: root.mix((Theme.barGroup - height) / 2, root.headY + (root.headTall - height) / 2)
        height: 22
        // The names beside the columns have the number.
        opacity: root.levels ? 1 - root.wideOpen : root.hangs ? 0 : 1
        textFormat: Text.StyledText
        text: shows ? Theme.digits(root.what.figure) : ""
        weight: root.t > 0.5 ? Font.Bold : Font.Normal
        font.pixelSize: root.mix(Theme.textBar, root.panel.letters)
        color: root.what.tone ?? Colors.glassInk
    }
    Flip {
        id: flip
        visible: root.what.flip !== undefined && root.words > 0
        opacity: root.words * (enabled ? 1 : 0.5)
        x: root.width - 22 + root.headX - width
        y: root.headY + (root.headTall - height) / 2
        enabled: root.what.flip?.can ?? false
        on: root.what.flip?.on ?? false
        onFlipped: root.what.flip.act()
    }

    // Clear all is in the head: below a long list nobody finds it.
    Item {
        visible: (root.body?.clears ?? false) && opacity > 0
        opacity: root.words * root.wideOpen
        x: (root.hangs ? root.width - 22 + root.headX : figure.x - 16) - width
        y: root.headY + (root.headTall - height) / 2
        width: 24 + clear.implicitWidth
        height: 22
        Icon {
            anchors.verticalCenter: parent.verticalCenter
            visible: !ShellState.altHeld
            name: "trash"
            size: 16
            color: clear.color
        }
        Label {
            use: "key"
            height: parent.height
            visible: ShellState.altHeld
            text: "c"
            font.pixelSize: root.panel.letters
            color: Colors.glassBright
        }
        Label {
            id: clear
            x: 24
            height: parent.height
            text: Tr.t("notifications.clear")
            weight: Font.Bold
            font.pixelSize: root.panel.letters
            color: sweep.containsMouse ? Colors.glassInk : Colors.glassBright
        }
        MouseArea {
            id: sweep
            anchors.fill: parent
            anchors.margins: -6
            hoverEnabled: true
            cursorShape: Qt.PointingHandCursor
            onClicked: Notifs.clear()
        }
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
        readonly property real side: root.levels ? 0 : 12
        // Its rows go past it where the sides lean.
        readonly property real lean: Math.ceil(root.panel.side * root.height / 2)
        x: side - lean
        y: root.levels ? root.above + root.head : root.headY + root.headTall + 8
        width: root.width - 2 * side + 2 * lean
        height: Math.max(0, root.height - y - (root.levels ? 0 : 12) - root.under)
        contentHeight: root.levels ? height : root.body?.implicitHeight ?? 0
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
            x: view.lean
            width: root.width - 2 * view.side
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
    Steps {
        column: root.levels ? null : root.body
        slant: root.panel.side
        middle: root.goalH / 2 - view.y + view.contentY
    }
    // More than fits: a slim bar beside it.
    Rail {
        x: root.width - 11 + root.aside(view.y + view.height / 2)
        y: view.y
        height: view.height
        visible: view.clip && view.visible
        opacity: view.opacity
        slant: root.panel.side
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
