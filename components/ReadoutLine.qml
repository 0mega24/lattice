import QtQuick
import QtQuick.Layouts
import qs.theme

// A line of the desktop readout: name, a quiet note, the value and its unit, with an edge that holds
// on any wallpaper.
RowLayout {
    id: root
    property string name
    property string note
    property string value
    property string unit
    property color ink: Colors.ink
    property color soft: Colors.dim
    property color edge: "transparent"
    Layout.fillWidth: true
    spacing: 8
    Label {
        text: root.name
        color: root.ink
        font.weight: Font.DemiBold
        style: Text.Outline
        styleColor: root.edge
    }
    Label {
        Layout.fillWidth: true
        text: root.note
        color: root.soft
        mono: true
        font.pixelSize: 13
        font.weight: Font.DemiBold
        style: Text.Outline
        styleColor: root.edge
    }
    Label {
        text: root.value
        color: root.ink
        font.weight: Font.DemiBold
        style: Text.Outline
        styleColor: root.edge
    }
    Label {
        visible: text !== ""
        text: root.unit
        color: root.soft
        mono: true
        font.pixelSize: 13
        font.weight: Font.DemiBold
        style: Text.Outline
        styleColor: root.edge
    }
}
