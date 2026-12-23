import QtQuick

// An icon to click, with its key and a word beside it when it has them. What is chosen is on a tile, as in the launcher.
Item {
    id: root
    property string icon
    property color ink: LockTheme.foreground
    property string word: ""
    property string key: ""
    // The main one of its row, and the one that the keys are at.
    property bool lit: false
    property bool at: false
    signal clicked
    signal entered
    implicitWidth: word === "" ? 44 : row.width + 28
    width: implicitWidth
    height: 44
    Rectangle {
        anchors.fill: parent
        radius: 10
        color: root.lit || root.at ? LockTheme.chosen : LockTheme.alpha(ink, area.containsMouse ? 0.12 : 0)
    }
    Row {
        id: row
        anchors.centerIn: parent
        spacing: 9
        LockIcon {
            anchors.verticalCenter: parent.verticalCenter
            name: root.icon
            size: 20
            color: root.lit || root.at ? LockTheme.foreground : root.ink
        }
        LockWords {
            visible: root.key !== ""
            anchors.verticalCenter: parent.verticalCenter
            text: root.key
            strong: true
            color: LockTheme.bright
        }
        LockWords {
            visible: root.word !== ""
            anchors.verticalCenter: parent.verticalCenter
            text: root.word
            color: root.lit || root.at ? LockTheme.foreground : root.ink
        }
    }
    MouseArea {
        id: area
        anchors.fill: parent
        hoverEnabled: true
        cursorShape: Qt.PointingHandCursor
        onEntered: root.entered()
        onClicked: root.clicked()
    }
}
