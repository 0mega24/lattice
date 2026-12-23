import QtQuick
import QtQuick.Layouts
import qs.config
import qs.theme
import qs.services
import qs.components

// The day, its number and the month.
ColumnLayout {
    readonly property bool ready: true
    spacing: 0
    Heading {
        Layout.preferredWidth: 120 * Config.textScale
        text: Qt.formatDate(Clock.date, "dddd")
    }
    Label {
        Layout.topMargin: 22
        text: Clock.date.getDate()
        font.pixelSize: 44
        font.weight: Font.DemiBold
    }
    Label {
        text: Qt.formatDate(Clock.date, "MMMM")
        color: Colors.dim
        font.pixelSize: Theme.textSmall
    }
}
