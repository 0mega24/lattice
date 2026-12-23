import QtQuick
import qs.config
import qs.theme
import qs.components

// One piece of the island: as wide as what is in it, and gone while it has nothing to say. A
// cut to a neighbour has the small slant; an end that stands alone is straight. The gap before it belongs to it.
Item {
    id: root
    property bool on: true
    property real wide: height
    property bool first: false
    property bool last: false
    property bool chosen: false
    property color tone: Colors.glass
    // Corners and gaps of a piece of the launcher, as small as the island is against it.
    property real scaled: 1
    // The cover of the song in place of the glass.
    property string picture: ""
    property real gap: first ? 0 : Config.pieceGap * scaled
    default property alias content: body.data
    // How far its left side is moved in, where the cut goes on below it.
    property real inset: 0
    signal clicked
    readonly property alias hovered: hand.hovered

    property real shown: on ? 1 : 0
    property real room: wide
    Behavior on shown {
        Glide {}
    }
    Behavior on room {
        enabled: root.shown > 0
        Glide {}
    }
    width: shown * (gap + room)
    height: parent?.height ?? 0
    visible: shown > 0

    Piece {
        id: ground
        x: parent.width - width
        width: Math.max(0, parent.width - root.gap * root.shown - root.inset)
        height: parent.height
        before: root.first ? 0 : Theme.tanChosen
        after: root.last ? 0 : Theme.tanChosen
        color: root.chosen ? Colors.glassChosen : root.tone
        radius: Theme.radiusPiece * root.scaled
        visible: !cover.there
        Behavior on after {
            Glide {}
        }
    }
    CutPicture {
        id: cover
        anchors.fill: ground
        before: ground.before
        after: ground.after
        radius: ground.radius
        source: root.picture
    }
    MouseArea {
        id: touch
        anchors.fill: ground
        acceptedButtons: Qt.LeftButton
        cursorShape: Qt.PointingHandCursor
        hoverEnabled: true
        onClicked: root.clicked()
    }
    Piece {
        anchors.fill: ground
        before: ground.before
        after: ground.after
        color: Colors.accent
        radius: ground.radius
        opacity: 0.14
        visible: touch.containsMouse && !root.chosen && !cover.there
    }
    HoverHandler {
        id: hand
    }
    Item {
        id: body
        x: ground.x
        width: ground.width
        height: parent.height
        clip: true
        // The words come after the piece has its room.
        opacity: Math.max(0, root.shown * 2 - 1)
    }
}
