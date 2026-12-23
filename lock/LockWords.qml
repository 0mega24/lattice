import QtQuick

Text {
    property bool strong: false
    readonly property var face: strong ? LockTheme.faces.title : LockTheme.faces.words
    color: LockTheme.foreground
    font.family: face.family
    font.weight: face.weight
    font.variableAxes: face.axes
    font.pixelSize: 15
    textFormat: Text.PlainText
    elide: Text.ElideRight
}
