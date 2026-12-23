import QtQuick

// An icon to click, with a word beside it when it has one, and its key.
Item {
    id: root
    property string icon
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
        color: root.lit ? LockTheme.accent : LockTheme.alpha(LockTheme.foreground, area.containsMouse || root.at ? 0.14 : 0)
        border.width: root.at ? 2 : 0
        border.color: LockTheme.accent
    }
    Row {
        id: row
        anchors.centerIn: parent
        spacing: 9
        LockIcon {
            anchors.verticalCenter: parent.verticalCenter
            name: root.icon
            size: 20
            color: root.lit ? LockTheme.textOnAccent : LockTheme.foreground
        }
        LockWords {
            visible: root.word !== ""
            anchors.verticalCenter: parent.verticalCenter
            text: root.word
            color: root.lit ? LockTheme.textOnAccent : LockTheme.foreground
        }
        LockWords {
            visible: root.key !== ""
            anchors.verticalCenter: parent.verticalCenter
            text: root.key
            font.pixelSize: 13
            color: root.lit ? LockTheme.textOnAccent : LockTheme.accent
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
