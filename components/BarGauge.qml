import QtQuick
import QtQuick.Layouts
import qs.theme

// A level as a bar: label left, value right, the bar below.
ColumnLayout {
    id: gauge
    property string label
    property string value
    property real level: 0
    property color fill: Colors.accent
    Layout.fillWidth: true
    Layout.preferredWidth: 1
    spacing: 6
    RowLayout {
        Layout.fillWidth: true
        Label {
            Layout.fillWidth: true
            text: gauge.label
            color: Colors.dim
            font.pixelSize: Theme.textSmall
        }
        Label {
            text: gauge.value
            mono: true
            font.weight: Font.DemiBold
        }
    }
    Rectangle {
        Layout.fillWidth: true
        implicitHeight: 6
        radius: 3
        color: Colors.layer3
        Rectangle {
            width: parent.width * Math.max(0, Math.min(1, gauge.level))
            height: parent.height
            radius: 3
            color: gauge.fill
        }
    }
}
