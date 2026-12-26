import QtQuick
import qs.config
import qs.theme
import qs.components

// A key on a window: a straight piece of glass with the key large, and where the window does not say it itself, whose it is.
Piece {
    id: root
    property string key
    property string picture
    property string words
    readonly property int tall: Math.round(44 * Config.textScale)
    // Light enough to be found on a dark window.
    color: Colors.glassLit
    implicitWidth: Math.max(tall, sign.implicitWidth + 28)
    width: implicitWidth
    height: tall
    Anim on scale {
        from: 0.6
        to: 1
        easing.bezierCurve: Motion.expressive
    }
    Label {
        id: sign
        x: root.words ? 14 : (root.width - width) / 2
        height: root.height
        width: root.words ? Math.max(implicitWidth, Math.round(18 * Config.textScale)) : implicitWidth
        text: root.key
        textFormat: Text.PlainText
        use: "key"
        weight: Font.Bold
        font.pixelSize: Math.round(Math.min(24 * Config.textScale, root.height * 0.75))
        color: Colors.glassBright
    }
    AppIcon {
        id: icon
        visible: root.picture !== ""
        x: sign.x + sign.width + 12
        anchors.verticalCenter: parent.verticalCenter
        size: Math.round(20 * Config.textScale)
        source: root.picture
    }
    Label {
        x: icon.visible ? icon.x + icon.width + 10 : icon.x
        height: root.height
        width: root.width - x - 14
        text: root.words
        textFormat: Text.PlainText
        maximumLineCount: 1
        font.pixelSize: Math.round(Config.controlsText * Config.textScale)
        color: Colors.glassInk
    }
}
