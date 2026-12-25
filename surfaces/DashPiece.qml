pragma ComponentBehavior: Bound
import QtQuick
import qs.config
import qs.theme
import qs.services
import qs.components

// One piece of the dashboard: its ground, and what it says folded and open. The one of the music is the cover itself.
Item {
    id: root
    required property string modelData
    property var panel
    readonly property string name: modelData
    readonly property bool open: panel.open === name
    readonly property bool first: panel.here[0] === name
    readonly property bool last: panel.here[panel.here.length - 1] === name
    readonly property bool covers: name === "music"
    readonly property real t: panel.shown
    readonly property var slot: panel.slot(name)
    readonly property var goal: panel.goals[name]
    property real goalX: goal.x
    property real goalW: goal.w
    Behavior on goalX {
        enabled: root.t === 1
        Unfold {}
    }
    Behavior on goalW {
        enabled: root.t === 1
        Unfold {}
    }
    function mix(a, b) {
        return a + (b - a) * t;
    }
    x: mix(slot.x, goalX)
    y: mix(slot.y, panel.above)
    width: Math.max(0, mix(slot.w, goalW))
    height: Math.max(1, mix(slot.h, panel.high))
    visible: goalW > 1
    // What the island does not have waits behind it.
    z: slot.late ? 0 : 1
    opacity: slot.late ? Math.min(1, t * 3) : 1

    // 0 folded, 1 open.
    property real wideOpen: open ? 1 : 0
    Behavior on wideOpen {
        enabled: root.t === 1
        Unfold {}
    }
    readonly property real words: Math.max(0, Math.min(1, (t - 0.6) / 0.4))
    readonly property real before: mix(slot.before, Theme.tanChosen)
    readonly property real after: mix(slot.after, Theme.tanChosen)
    readonly property real corner: mix(slot.radius, Theme.radiusPiece)

    // The cover beside the words of the open music.
    readonly property real coverWide: covers ? Math.min(390 * Config.textScale, Math.max(goal.open * 0.3, goal.open - 360 * Config.textScale)) : 0
    readonly property real cover: covers ? width + (coverWide - width) * wideOpen * t : 0

    Piece {
        x: root.covers && art.there ? root.cover + root.panel.gap * root.wideOpen * root.t : 0
        width: root.width - x
        height: root.height
        visible: width > 1
        before: root.before
        after: root.after
        radius: root.corner
        readonly property color tone: Colors.blend(root.slot.tone, root.panel.glass, root.t)
        color: hand.containsMouse && !root.open ? Colors.blend(tone, Colors.accent, 0.18) : tone
        Behavior on color {
            enabled: root.t === 1
            ColorAnimation {
                duration: Motion.moderate1
            }
        }
    }
    CutPicture {
        id: art
        width: root.cover
        height: root.height
        before: root.before
        after: root.after
        radius: root.corner
        source: root.covers ? Media.art : ""
    }
    Icon {
        anchors.centerIn: art
        visible: root.covers && !art.there
        opacity: root.words
        name: "music"
        size: 28
        color: Colors.glassBright
    }
    Piece {
        anchors.fill: art
        before: root.before
        after: root.after
        radius: root.corner
        color: Colors.accent
        opacity: 0.14
        visible: art.there && hand.containsMouse && !root.open
    }
    MouseArea {
        id: hand
        anchors.fill: parent
        hoverEnabled: !root.open
        cursorShape: root.open ? Qt.ArrowCursor : Qt.PointingHandCursor
        onClicked: if (!root.open)
            root.panel.show(root.name)
        onWheel: w => root.open ? w.accepted = false : root.panel.step(w.angleDelta.y < 0 ? 1 : -1)
    }

    readonly property real from: first ? panel.past + 32 : 28
    readonly property real till: last ? panel.past + 32 : 28
    // Each face has the size it ends with, so nothing in it moves while the piece does; the piece cuts off what it has no room for yet.
    Slanted {
        anchors.fill: parent
        clip: root.t < 1 || root.wideOpen > 0 && root.wideOpen < 1
        Item {
            x: root.from
            y: 18
            width: root.goal.fold - root.from - root.till
            height: root.panel.high - 36
            opacity: root.words * Math.max(0, 1 - 2.5 * root.wideOpen)
            visible: opacity > 0
            Loader {
                anchors.fill: parent
                active: parent.visible
                sourceComponent: root.said?.folded ?? null
            }
            // The key of the piece, while alt is down.
            Upright {
                height: Math.round(28 * Config.textScale)
                visible: ShellState.altHeld
                Rectangle {
                    anchors.right: parent.right
                    width: height
                    height: parent.height
                    radius: Theme.radiusBar
                    color: Colors.alpha(Colors.raised, 0.8)
                    DashText {
                        anchors.centerIn: parent
                        use: "key"
                        text: String(root.panel.here.indexOf(root.name) + 1)
                        color: Colors.glassBright
                    }
                }
            }
        }
        Item {
            readonly property real beside: root.covers ? root.panel.gap + 28 : root.from
            // The words of the music stay beside the cover while it narrows.
            x: beside + Math.max(root.coverWide, root.cover)
            y: 18
            width: root.goal.open - root.coverWide - beside - root.till
            height: root.panel.high - 36
            opacity: root.words * Math.max(0, (root.wideOpen - 0.6) / 0.4)
            visible: opacity > 0
            enabled: root.open
            Loader {
                id: sheet
                anchors.fill: parent
                active: root.open || root.wideOpen > 0
                sourceComponent: root.said?.opened ?? null
            }
        }
    }
    function handleKey(event) {
        return sheet.item?.handleKey?.(event) ?? false;
    }
    readonly property Item said: plugged.item ?? content.item
    // The piece of a plugin.
    Loader {
        id: plugged
        source: root.name.startsWith("plugin:") ? Plugins.url(root.name, "Dash") : ""
    }
    // What is said, apart from where: an item with the components `folded` and `opened`.
    Loader {
        id: content
        sourceComponent: ({
                system: systemC,
                music: musicC,
                today: todayC,
                weather: weatherC,
                storage: storageC,
                work: workC
            })[root.name] ?? null
    }
    Component {
        id: systemC
        DashSystem {}
    }
    Component {
        id: musicC
        DashMusic {
            panel: root.panel
        }
    }
    Component {
        id: todayC
        DashToday {
            panel: root.panel
        }
    }
    Component {
        id: weatherC
        DashWeather {}
    }
    Component {
        id: storageC
        DashStorage {}
    }
    Component {
        id: workC
        DashWork {
            panel: root.panel
        }
    }
}
