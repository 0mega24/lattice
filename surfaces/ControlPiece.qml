import QtQuick
import qs.config
import qs.theme
import qs.services
import qs.components

// One icon of the controls (`pieces` of the panel, by name). One that is in the bar too looks as there. A switch that is on
// is filled.
Item {
    id: root
    required property string modelData
    property var panel
    readonly property string name: modelData
    readonly property var what: panel.pieces[name]
    readonly property var place: panel.places[name]
    readonly property var start: panel.starts[name] ?? null
    readonly property bool filled: !what.sheet && what.on === true
    // The keys are on this switch.
    readonly property bool focused: panel.at === name && !what.sheet
    x: place ? panel.mix(start?.x ?? place.x, place.x, panel.shown) : 0
    width: place?.w ?? 0
    height: Theme.barGroup
    opacity: start ? 1 : panel.shown

    property real held: filled ? 1 : 0
    Behavior on held {
        Glide {}
    }
    Piece {
        x: root.place?.from ?? 0
        y: root.panel.inset
        width: root.place?.wide ?? 0
        height: parent.height - 2 * y
        before: Theme.tanChosen
        radius: Theme.inner(Theme.radiusGroup, 4)
        color: Colors.blend(Colors.alpha(Colors.glassInk, root.focused ? 0.24 : over.containsMouse ? 0.12 : 0), root.what.fill ?? Colors.glassBright, root.held)
        opacity: root.panel.shown
    }
    // On one that is filled the ground cannot show the keys.
    Piece {
        x: (parent.width - width) / 2
        y: parent.height - 9
        width: 12
        height: 2
        radius: 0
        color: Colors.raised
        visible: root.focused && root.filled
    }
    readonly property color tone: filled ? Colors.mix(start ? what.tone : Colors.ink, Colors.raised, panel.shown) : what.tone ?? Colors.ink
    Icon {
        id: sign
        x: (root.start?.at ?? root.width / 2) - width / 2
        y: (root.height - height) / 2
        visible: !ShellState.altHeld
        name: root.what.icon
        color: root.tone
    }
    // While alt is held each piece shows its key in the place of its icon.
    Label {
        visible: ShellState.altHeld
        x: sign.x + (sign.width - width) / 2
        height: parent.height
        use: "key"
        text: root.what.key
        font.pixelSize: root.panel.letters
        color: root.filled ? Colors.raised : Colors.glassBright
    }
    Label {
        x: sign.x + sign.width + 5
        height: parent.height
        visible: root.start !== null
        text: root.what.figure ?? ""
        font.pixelSize: Theme.textSmall
        color: root.tone
    }
    Icon {
        x: root.start?.more ?? 0
        y: (root.height - height) / 2
        visible: root.start !== null && !!root.what.more
        name: root.what.more?.[0] ?? ""
        color: root.what.more?.[1] ?? Colors.ink
    }
    MouseArea {
        id: over
        anchors.fill: parent
        hoverEnabled: true
        cursorShape: Qt.PointingHandCursor
        onClicked: root.panel.press(root.name)
        onWheel: w => {
            if (root.name === "levels")
                Audio.setVolume(Audio.volume + (w.angleDelta.y > 0 ? 5 : -5));
        }
    }
}
