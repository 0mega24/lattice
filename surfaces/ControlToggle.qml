import QtQuick
import qs.config
import qs.theme
import qs.components

// A switch or an action: its icon above its word. On, it has the tone of what is chosen.
ControlPiece {
    id: root
    property string icon
    property string words
    property int letters: Math.round(Config.controlsText * Config.textScale)
    told: name.has
    Icon {
        anchors.horizontalCenter: parent.horizontalCenter
        y: Math.round(parent.height * 0.18)
        name: root.icon
        size: 18
        color: root.on ? Colors.glassBright : Colors.glassDim
    }
    KeyText {
        id: name
        anchors.horizontalCenter: parent.horizontalCenter
        width: Math.min(implicitWidth, parent.width - 10)
        height: Math.round(root.letters * 1.4)
        y: Math.round(parent.height * 0.92) - height
        words: root.words
        key: root.key
        font.pixelSize: root.letters
        color: root.on ? Colors.glassInk : Colors.glassDim
        litColor: Colors.glassBright
    }
}
