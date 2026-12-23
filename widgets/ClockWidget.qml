import QtQuick
import QtQuick.Layouts
import qs.config
import qs.theme
import qs.services
import qs.components

// The time and the date straight on the wallpaper: white ink with a dark edge reads on any picture.
ColumnLayout {
    id: root
    readonly property bool ready: true
    readonly property color edge: Colors.alpha(Colors.shade(Colors.baseSat, 0.06), 0.7)
    spacing: 6
    Label {
        text: Qt.formatTime(Clock.date, Config.use24Hour ? "HH:mm" : "h:mm")
        mono: true
        font.pixelSize: 96
        font.weight: Font.Bold
        color: Colors.shade(Colors.baseSat * 0.6, 0.95)
        style: Text.Outline
        styleColor: root.edge
    }
    Label {
        text: Qt.formatDate(Clock.date, "dddd d MMMM").toLowerCase()
        mono: true
        font.pixelSize: Theme.textTitle
        font.weight: Font.DemiBold
        color: Colors.shade(Colors.baseSat * 0.8, 0.86)
        style: Text.Outline
        styleColor: root.edge
    }
}
