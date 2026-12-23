import QtQuick
import QtQuick.Effects

Text {
    property bool strong: false
    // On a sharp picture: a soft shadow, so light words can be read on a light sky.
    property bool shaded: false
    readonly property var face: strong ? LockTheme.faces.title : LockTheme.faces.words
    color: LockTheme.foreground
    font.family: face.family
    font.weight: face.weight
    font.variableAxes: face.axes
    font.pixelSize: 15
    textFormat: Text.PlainText
    elide: Text.ElideRight
    layer.enabled: shaded
    layer.effect: MultiEffect {
        autoPaddingEnabled: false
        paddingRect: Qt.rect(24, 24, 24, 24)
        shadowEnabled: true
        shadowColor: "black"
        shadowBlur: 0.25
        shadowVerticalOffset: 1
    }
}
