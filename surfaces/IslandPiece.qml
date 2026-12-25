import QtQuick
import qs.theme
import qs.components

// One piece of the island: as wide as what is in it, and gone while it has nothing to say. A
// cut to a neighbor has the small slant; an end that stands alone is straight. The gap before it belongs to it.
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
    property real gap: first ? 0 : Theme.barInset
    // Small corners at a cut, as in the rest of the bar.
    readonly property real corner: Math.min(ground.radius, Theme.radiusCut)
    default property alias content: body.data
    // How far its left side is moved in, where the cut goes on below it.
    property real inset: 0
    // How far the dashboard has taken the island (0 to 1), whether it goes on with this piece there, whether the
    // island is lent to it, and whether nothing else shows in its place now (1).
    property real away: 0
    property real calm: 1
    property bool taken: false
    property bool lent: false
    // The piece of the dashboard stands in its place from the first moment, so it goes at once.
    readonly property real ground: taken && lent ? 1 - calm : Math.max(0, 1 - 3 * away)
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
        radiusBefore: root.first ? radius : root.corner
        radiusAfter: root.last ? radius : root.corner
        visible: !cover.there
        opacity: root.ground
        Behavior on after {
            Glide {}
        }
    }
    CutPicture {
        id: cover
        anchors.fill: ground
        before: ground.before
        after: ground.after
        radiusBefore: ground.radiusBefore
        radiusAfter: ground.radiusAfter
        source: root.picture
        opacity: root.ground
    }
    MouseArea {
        id: touch
        anchors.fill: ground
        // To the edge of the screen, and no gap between two pieces.
        anchors.topMargin: -Theme.barInset
        anchors.leftMargin: root.first ? 0 : -root.gap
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
        radiusBefore: ground.radiusBefore
        radiusAfter: ground.radiusAfter
        opacity: 0.14
        visible: touch.containsMouse && !root.chosen && !cover.there && root.away === 0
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
        opacity: Math.max(0, root.shown * 2 - 1) * Math.max(0, 1 - 3 * root.away)
    }
}
