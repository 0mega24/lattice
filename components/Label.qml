import QtQuick
import QtQuick.Layouts
import qs.theme

// Text in the font of its use (config/fonts.js): words, title, typed, key, code or clock
// (a clock that ticks). `weight` from DemiBold up gives a title. Numbers are always tabular. A value that changes
// (a level, a percentage) sets `reserve` to its widest text, so it keeps one
// width and nothing next to it moves.
Text {
    id: root
    property int weight: Font.Normal
    property string use: weight >= Font.DemiBold ? "title" : "words"
    readonly property var face: Theme.faces[weight >= Font.DemiBold ? use + "Strong" : use]
    property string reserve: ""
    readonly property real reserved: reserve ? Math.ceil(metrics.advanceWidth) : 0
    // Names come from web pages and other programs: Qt would read markup in them, and load its pictures.
    textFormat: Text.PlainText
    color: Colors.ink
    font.family: face.family
    font.weight: face.weight
    font.variableAxes: face.axes
    font.pixelSize: Theme.textBody
    font.features: ({
            "tnum": 1
        })
    elide: Text.ElideRight
    verticalAlignment: Text.AlignVCenter
    width: reserve ? reserved : implicitWidth
    Layout.preferredWidth: reserve ? reserved : -1
    horizontalAlignment: reserve ? Text.AlignRight : Text.AlignLeft
    TextMetrics {
        id: metrics
        font: root.font
        text: root.reserve
    }
}
