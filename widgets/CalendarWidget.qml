pragma ComponentBehavior: Bound
import QtQuick
import QtQuick.Layouts
import qs.config
import qs.theme
import qs.services
import qs.components

// This month, from Monday.
ColumnLayout {
    id: root
    readonly property bool ready: true
    // A number only signals when the day changes, so the grid is not made again each minute.
    readonly property int day: Clock.date.getDate()
    readonly property int month: Clock.date.getMonth()
    readonly property int year: Clock.date.getFullYear()
    readonly property int first: (new Date(year, month, 1).getDay() + 6) % 7
    readonly property int length: new Date(year, month + 1, 0).getDate()
    spacing: 6
    Heading {
        text: Qt.formatDate(new Date(root.year, root.month, 1), "MMMM")
        value: root.year
    }
    Grid {
        columns: 7
        Repeater {
            model: root.first + root.length
            Rectangle {
                id: cell
                required property int index
                readonly property int number: index - root.first + 1
                readonly property bool today: number === root.day
                width: 30 * Config.textScale
                height: 22 * Config.textScale
                radius: Theme.radiusChip
                color: today ? Colors.accent : "transparent"
                Label {
                    anchors.centerIn: parent
                    visible: cell.number > 0
                    text: cell.number
                    font.pixelSize: Theme.textSmall
                    font.weight: cell.today ? Font.Bold : Font.Normal
                    color: cell.today ? Colors.onAccent : cell.index % 7 > 4 ? Colors.dim : Colors.ink
                }
            }
        }
    }
}
