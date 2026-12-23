import QtQuick
import QtQuick.Layouts
import qs.config
import qs.theme
import qs.services
import qs.components

// The time and the date straight on the wallpaper: white ink with a dark edge reads on any picture.
// With the big clock behind the subject only the day and the date stay here.
ColumnLayout {
    id: root
    readonly property bool ready: true
    readonly property color edge: Colors.alpha(Colors.shade(Colors.baseSat, 0.06), 0.7)
    spacing: DeepClock.on ? 0 : 6
    Label {
        text: DeepClock.on ? Qt.formatDate(Clock.date, "dddd") : DeepClock.text
        use: DeepClock.on ? "title" : "clock"
        font.pixelSize: DeepClock.on ? 34 : 96
        weight: Font.Bold
        color: Colors.shade(Colors.baseSat * 0.6, 0.95)
        style: Text.Outline
        styleColor: root.edge
    }
    Label {
        text: DeepClock.on ? Qt.formatDate(Clock.date, "d MMMM") : Qt.formatDate(Clock.date, "dddd d MMMM").toLowerCase()
        font.pixelSize: DeepClock.on ? Theme.textLarge : Theme.textTitle
        weight: Font.DemiBold
        color: Colors.shade(Colors.baseSat * 0.8, 0.86)
        style: Text.Outline
        styleColor: root.edge
    }
}
