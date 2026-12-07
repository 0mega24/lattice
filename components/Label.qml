import QtQuick
import QtQuick.Layouts
import qs.theme

// Text in the Lattice rule: 0xProto Propo for words, 0xProto Mono (mono: true) for
// values, keys and code. Numbers are always tabular. A value that changes
// (a level, a percentage) sets `reserve` to its widest text, so it keeps one
// width and nothing next to it moves.
Text {
    id: root
    property bool mono: false
    property string reserve: ""
    readonly property real reserved: reserve ? Math.ceil(metrics.advanceWidth) : 0
    color: Colors.ink
    font.family: mono ? Theme.mono : Theme.sans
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
