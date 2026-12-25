import QtQuick
import qs.theme

// The press on a slice of the bar (its parent). It goes on to the edge of the screen and over half of the gap to the next slice, so a pointer
// thrown at the edge, or put between two slices, is never beside them.
MouseArea {
    property real beside: Theme.barInset / 2
    anchors.fill: parent
    anchors.topMargin: -Theme.barInset
    anchors.leftMargin: parent.atLeft ? -Theme.barInset : -beside
    anchors.rightMargin: parent.atRight ? -Theme.barInset : -beside
    hoverEnabled: true
    cursorShape: Qt.PointingHandCursor
}
