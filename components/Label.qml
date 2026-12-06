import QtQuick
import qs.theme

// Text in the Lattice rule: 0xProto Propo for words, 0xProto Mono (mono: true) for
// values, keys and code. Numbers are always tabular.
Text {
    property bool mono: false
    color: Colors.ink
    font.family: mono ? Theme.mono : Theme.sans
    font.pixelSize: Theme.textBody
    font.features: ({
            "tnum": 1
        })
    elide: Text.ElideRight
    verticalAlignment: Text.AlignVCenter
}
