import QtQuick

// Lattice: a key shown as a chip, as in the shell's panels (r4, mono).
Rectangle {
    id: root
    property string key: ""
    property bool active: false
    property var theme: null
    visible: key !== ""
    implicitWidth: Math.max(18, label.implicitWidth + 10)
    implicitHeight: 18
    width: implicitWidth
    height: implicitHeight
    radius: 4
    color: active ? Qt.rgba(0, 0, 0, 0.18) : Qt.rgba(1, 1, 1, 0.1)
    Text {
        id: label
        anchors.centerIn: parent
        text: root.key
        color: root.active && root.theme ? root.theme.accentText : (root.theme ? root.theme.barText : "white")
        font.family: "0xProto Nerd Font Mono"
        font.pixelSize: 11
    }
}
