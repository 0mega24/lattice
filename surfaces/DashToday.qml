pragma ComponentBehavior: Bound
import QtQuick
import qs.config
import qs.theme
import qs.services
import qs.components

// The day: the time, large, what there is to say about it, and as many months as there is room for. They can go to others.
Item {
    id: root
    property var panel
    readonly property real k: Config.textScale
    readonly property string time: Qt.formatTime(Clock.date, Config.use24Hour ? "HH:mm" : "h:mm ap").split(" ")[0]
    // The week as ISO counts it: the one its thursday is in.
    readonly property int week: {
        const d = Clock.date, thursday = new Date(d.getFullYear(), d.getMonth(), d.getDate() + 3 - (d.getDay() + 6) % 7);
        const first = new Date(thursday.getFullYear(), 0, 4);
        return 1 + Math.round(((thursday - first) / 86400000 - 3 + (first.getDay() + 6) % 7) / 7);
    }
    readonly property string sun: {
        const now = Clock.hours * 60 + Clock.minutes, today = Weather.days.find(d => d.day.toDateString() === Clock.date.toDateString());
        if (!today)
            return "";
        const say = (what, t) => Tr.t(`sun.${what}.${now < t[0] * 60 + t[1] ? "is" : "was"}`, {
                time: Qt.formatTime(new Date(2000, 0, 1, t[0], t[1]), Config.use24Hour ? "HH:mm" : "h:mm ap")
            });
        return now < today.rise[0] * 60 + today.rise[1] ? say("rise", today.rise) : say("set", today.set);
    }

    readonly property Component folded: DashFold {
        id: fold
        name: Tr.date(Clock.date, Tr.t("date.weekday"))
        large: root.time
        Item {
            width: 1
            height: 14 * root.k
        }
        Upright {
            height: Math.round(30 * root.k)
            DashText {
                height: parent.height
                text: Tr.date(Clock.date, Tr.t("date.day"))
            }
        }
        DashMonth {
            width: parent.width
            spare: false
            row: (fold.room - 50 * root.k) / (weeks + 1)
        }
    }

    readonly property Component opened: Item {
        id: sheet
        property int offset: 0
        readonly property real between: 44 * root.k
        // What is to come stands at the right of the months, where there is room for one beside it.
        readonly property real aside: width >= 440 * root.k ? Math.round(Math.max(190 * root.k, Math.min(340 * root.k, width * 0.38))) : 0
        // With little room it stands beside the months only, and the clock has the whole width.
        readonly property bool tight: width < 540 * root.k
        readonly property real room: width - (aside ? aside + between : 0)
        readonly property int fit: Math.max(1, Math.min(4, Math.floor((room + between) / (230 * root.k + between))))
        property real day: 0
        // The rows of all the months are as high as the longest one leaves room for.
        readonly property int weeks: {
            const d = Clock.date;
            let most = 4;
            for (let i = 0; i < fit; i++) {
                const first = new Date(d.getFullYear(), d.getMonth() + offset + i, 1), days = new Date(d.getFullYear(), d.getMonth() + offset + i + 1, 0).getDate();
                most = Math.max(most, Math.ceil(((first.getDay() + 6) % 7 + days) / 7));
            }
            return most;
        }
        readonly property real clockTall: Math.round(128 * root.k)
        function handleKey(event) {
            const key = event.key;
            if (key === Qt.Key_Down || key === Qt.Key_J || key === Qt.Key_PageDown)
                offset++;
            else if (key === Qt.Key_Up || key === Qt.Key_K || key === Qt.Key_PageUp)
                offset--;
            else if (key === Qt.Key_Home || key === Qt.Key_T)
                offset = 0;
            else if (key === Qt.Key_N && aside)
                agenda.write();
            else
                return false;
            return true;
        }
        Upright {
            height: sheet.clockTall
            width: sheet.tight ? sheet.width : sheet.room
            Label {
                id: clock
                height: parent.height
                use: "clock"
                textFormat: Text.StyledText
                text: Config.clockAccent ? root.time.replace(":", `<font color="${Colors.accent}">:</font>`) : root.time
                readonly property int tall: Math.round(Math.min(112 * root.k, parent.width * 0.17))
                font.pixelSize: tall
                font.letterSpacing: -0.05 * tall
                color: Colors.glassInk
            }
            Column {
                x: clock.width + 40 * root.k
                width: parent.width - x
                anchors.verticalCenter: parent.verticalCenter
                DashText {
                    text: Clock.hours < 5 ? Tr.t("today.night") : Clock.hours < 12 ? Tr.t("today.morning") : Clock.hours < 18 ? Tr.t("today.afternoon") : Tr.t("today.evening")
                    color: Colors.glassDim
                }
                DashText {
                    width: parent.width
                    text: Tr.date(Clock.date, Tr.t("date.weekdayDay"))
                    weight: Font.Bold
                    font.pixelSize: Math.round(28 * root.k)
                }
                DashText {
                    width: parent.width
                    text: Tr.t("today.week", {
                        n: root.week
                    })
                    color: Colors.glassDim
                }
                DashText {
                    width: parent.width
                    visible: text !== ""
                    text: root.sun
                    color: Colors.glassDim
                }
            }
        }
        Row {
            y: sheet.clockTall + 6 * root.k
            spacing: sheet.between
            Repeater {
                model: sheet.fit
                Column {
                    id: one
                    required property int index
                    width: (sheet.room - (sheet.fit - 1) * sheet.between) / sheet.fit
                    Upright {
                        height: Math.round(34 * root.k)
                        DashText {
                            x: (days.cell - 26 * root.k) / 2
                            height: parent.height
                            text: Tr.date(days.month, days.month.getFullYear() === days.today.getFullYear() ? Tr.t("date.month") : Tr.t("date.monthYear"))
                            weight: Font.Bold
                            MouseArea {
                                anchors.fill: parent
                                enabled: sheet.offset !== 0
                                cursorShape: Qt.PointingHandCursor
                                onClicked: sheet.offset = 0
                            }
                        }
                        Row {
                            x: parent.width - width
                            height: parent.height
                            visible: one.index === sheet.fit - 1
                            Repeater {
                                model: [["chevron-left", -1], ["chevron-right", 1]]
                                Rectangle {
                                    id: turn
                                    required property var modelData
                                    width: height
                                    height: parent?.height ?? 0
                                    radius: Theme.radiusBar
                                    color: Colors.alpha(Colors.accent, touch.containsMouse ? 0.16 : 0)
                                    Icon {
                                        anchors.centerIn: parent
                                        name: turn.modelData[0]
                                        size: 18
                                        color: Colors.glassBright
                                    }
                                    MouseArea {
                                        id: touch
                                        anchors.fill: parent
                                        hoverEnabled: true
                                        cursorShape: Qt.PointingHandCursor
                                        onClicked: sheet.offset += turn.modelData[1]
                                    }
                                }
                            }
                        }
                    }
                    DashMonth {
                        id: days
                        open: sheet.aside > 0
                        picked: sheet.day
                        onUsed: day => sheet.day = sheet.day === day ? 0 : day
                        width: parent.width
                        offset: sheet.offset + one.index
                        // The next month says it itself when there is one beside this.
                        spare: sheet.fit === 1
                        row: (sheet.height - sheet.clockTall - 40 * root.k) / (1 + sheet.weeks)
                    }
                }
            }
        }
        DashAgenda {
            id: agenda
            visible: sheet.aside > 0
            panel: root.panel
            x: sheet.room + sheet.between
            width: sheet.aside
            y: sheet.tight ? sheet.clockTall : 0
            height: sheet.height - y
            day: sheet.day
            onCleared: sheet.day = 0
            HoverHandler {
                id: agendaHover
            }
        }
        WheelHandler {
            enabled: !agenda.visible || !agendaHover.hovered
            onWheel: w => sheet.offset += w.angleDelta.y > 0 ? -1 : 1
        }
    }
}
