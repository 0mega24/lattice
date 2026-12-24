pragma ComponentBehavior: Bound
import QtQuick
import qs.config
import qs.theme
import qs.services
import qs.components

// The days of a month, `offset` months from now. `spare` shows the days of the months beside it.
Column {
    id: root
    property int offset: 0
    property bool spare: true
    property real row: 30
    property bool weekdays: true
    // A day can be pressed; `picked` is the one that is.
    property bool open: false
    property real picked: 0
    signal used(real day)
    readonly property real cell: width / 7
    // A string only signals when the day changes, so the days are not made again each minute.
    readonly property string todayKey: Clock.date.getFullYear() + "-" + Clock.date.getMonth() + "-" + Clock.date.getDate()
    // Built from numbers: Qt cannot parse date strings.
    readonly property date today: {
        const [y, m, d] = todayKey.split("-").map(Number);
        return new Date(y, m, d);
    }
    readonly property date month: new Date(today.getFullYear(), today.getMonth() + offset, 1)
    readonly property int before: (month.getDay() + 6) % 7
    readonly property int weeks: Math.ceil((before + new Date(month.getFullYear(), month.getMonth() + 1, 0).getDate()) / 7)
    Upright {
        visible: root.weekdays
        height: root.row
        Repeater {
            model: [1, 2, 3, 4, 5, 6, 7].map(day => Tr.date(new Date(2024, 0, day), "ddd").toLowerCase())
            DashText {
                required property string modelData
                required property int index
                x: index * root.cell
                width: root.cell
                height: root.row
                elide: Text.ElideNone
                horizontalAlignment: Text.AlignHCenter
                text: root.cell < 38 * Config.textScale ? modelData[0] : modelData
                color: Colors.glassFaint
            }
        }
    }
    Repeater {
        model: root.weeks
        Upright {
            id: week
            required property int index
            height: root.row
            Repeater {
                model: 7
                Rectangle {
                    id: day
                    required property int index
                    readonly property date date: new Date(root.month.getFullYear(), root.month.getMonth(), 1 - root.before + week.index * 7 + index)
                    readonly property bool inside: date.getMonth() === root.month.getMonth()
                    readonly property bool now: inside && date.getTime() === root.today.getTime()
                    width: Math.min(root.cell, 46 * Config.textScale)
                    x: index * root.cell + (root.cell - width) / 2
                    y: (root.row - height) / 2
                    height: Math.min(root.row - 2, Math.round(33 * Config.textScale))
                    radius: Math.min(Theme.radiusBar, width / 4)
                    color: now ? Colors.accent : root.picked === date.getTime() ? Colors.glassChosen : Colors.alpha(Colors.accent, hand.containsMouse ? 0.16 : 0)
                    visible: inside || root.spare
                    DashText {
                        anchors.centerIn: parent
                        text: day.date.getDate()
                        weight: Font.Bold
                        opacity: day.inside ? 1 : 0.35
                        color: day.now ? Colors.onAccent : day.index > 4 ? Colors.glassFaint : Colors.glassInk
                    }
                    // Something is on that day.
                    Rectangle {
                        anchors.horizontalCenter: parent.horizontalCenter
                        y: parent.height - 5
                        width: 4
                        height: 4
                        radius: 2
                        visible: day.inside && Agenda.busy[day.date.getTime()] === true
                        color: day.now ? Colors.onAccent : Colors.accent
                    }
                    MouseArea {
                        id: hand
                        anchors.fill: parent
                        enabled: root.open && day.inside
                        hoverEnabled: enabled
                        cursorShape: Qt.PointingHandCursor
                        onClicked: root.used(day.date.getTime())
                    }
                }
            }
        }
    }
}
