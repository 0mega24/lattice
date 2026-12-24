pragma ComponentBehavior: Bound
import QtQuick
import qs.config
import qs.theme
import qs.services
import qs.components

// What is to come, beside the months: reminders and events, those of one day when one was pressed, and a field for a new reminder. A
// press on a reminder does it.
Item {
    id: root
    property var panel
    // Midnight of the pressed day, 0 for all.
    property real day: 0
    readonly property real k: Config.textScale
    readonly property real row: Math.round(30 * k)
    readonly property var items: day ? Agenda.on(day) : Agenda.next
    readonly property int fits: Math.max(1, Math.floor((height - head.height - field.height - 8 * k) / row))
    signal cleared
    function write() {
        field.focusInput();
    }
    Upright {
        id: head
        height: Math.round(34 * root.k)
        DashText {
            id: title
            height: parent.height
            width: Math.min(implicitWidth, parent.width - 30)
            text: root.day ? Tr.date(new Date(root.day), Tr.t("date.long")) : Tr.t("agenda.title")
            weight: Font.Bold
        }
        DashText {
            x: title.width + 12 * root.k
            width: parent.width - x - 30
            height: parent.height
            text: Agenda.error
            color: Colors.yellow
        }
        Icon {
            anchors.right: parent.right
            anchors.verticalCenter: parent.verticalCenter
            visible: root.day !== 0
            name: "x"
            size: 16
            color: back.containsMouse ? Colors.glassInk : Colors.glassDim
            MouseArea {
                id: back
                anchors.fill: parent
                anchors.margins: -8
                hoverEnabled: true
                cursorShape: Qt.PointingHandCursor
                onClicked: root.cleared()
            }
        }
    }
    ListView {
        id: list
        y: head.height
        width: parent.width
        height: root.fits * root.row
        clip: contentHeight > height
        boundsBehavior: Flickable.StopAtBounds
        model: root.items
        delegate: Upright {
            id: one
            required property var modelData
            readonly property bool mine: modelData.kind !== "event"
            width: list.width
            height: root.row
            Rectangle {
                x: -8
                width: parent.width + 8
                height: parent.height
                radius: Theme.radiusBar
                color: Colors.alpha(Colors.accent, hand.containsMouse && one.mine ? 0.16 : 0)
            }
            DashText {
                id: when
                width: Math.round(Math.min(92 * root.k, root.width * 0.4))
                height: parent.height
                text: Agenda.when(one.modelData)
                color: one.modelData.late ? Colors.yellow : Colors.glassDim
            }
            DashText {
                x: when.width + 8
                width: parent.width - x - 28
                height: parent.height
                text: one.modelData.text
            }
            Icon {
                x: parent.width - 22
                anchors.verticalCenter: parent.verticalCenter
                name: one.mine ? hand.containsMouse ? "check" : one.modelData.every ? "rotate" : "bell" : "calendar"
                size: 15
                color: hand.containsMouse && one.mine ? Colors.glassBright : Colors.glassFaint
            }
            MouseArea {
                id: hand
                anchors.fill: parent
                hoverEnabled: true
                enabled: one.mine
                cursorShape: Qt.PointingHandCursor
                onClicked: Agenda.done(one.modelData.id)
            }
        }
    }
    Upright {
        y: list.y
        height: root.row
        visible: root.items.length === 0
        DashText {
            width: parent.width
            height: parent.height
            text: root.day ? Tr.t("agenda.free") : Tr.t("agenda.none")
            color: Colors.glassFaint
        }
    }
    // More than fits.
    Rail {
        x: parent.width - width + 6
        y: list.y
        height: list.height
        visible: list.contentHeight > list.height + 1
        share: list.height / Math.max(1, list.contentHeight)
        at: list.contentY / Math.max(1, list.contentHeight - list.height)
        onAsked: at => list.contentY = at * (list.contentHeight - list.height)
    }
    Upright {
        y: parent.height - height
        height: field.height
        RibbonField {
            id: field
            placeholder: Tr.t("agenda.add")
            height: Math.round(34 * root.k)
            onAccepted: {
                if (Agenda.add(text, root.day)) {
                    text = "";
                    root.panel.keysBack();
                }
            }
            Keys.onEscapePressed: {
                text = "";
                root.panel.keysBack();
            }
        }
    }
}
