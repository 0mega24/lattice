import QtQuick
import QtQuick.Layouts
import qs.config
import qs.theme
import qs.components

// A key of the on-screen keyboard: a piece of glass, cut from its neighbours with the small slant.
Item {
    id: root
    property string label
    property string glyph: ""
    property real units: 1
    property bool accent: false
    signal pressed
    Layout.fillWidth: true
    Layout.preferredWidth: units * 100
    Layout.fillHeight: true
    Piece {
        anchors.fill: parent
        before: Theme.tanChosen
        color: root.accent ? Colors.glassChosen : hand.pressed ? Colors.glassLit : hand.containsMouse ? Colors.blend(Colors.glass, Colors.accent, 0.18) : Colors.glass
        Behavior on color {
            ColorAnimation {
                duration: Motion.fast2
            }
        }
    }
    Label {
        anchors.centerIn: parent
        visible: root.glyph === ""
        text: root.label
        font.pixelSize: Theme.textLarge
        color: Colors.glassInk
    }
    Glyph {
        anchors.centerIn: parent
        visible: root.glyph !== ""
        text: root.glyph
        size: 20
        color: Colors.glassInk
    }
    MouseArea {
        id: hand
        anchors.fill: parent
        hoverEnabled: true
        cursorShape: Qt.PointingHandCursor
        onClicked: root.pressed()
    }
}
