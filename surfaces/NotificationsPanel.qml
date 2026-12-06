pragma ComponentBehavior: Bound
import QtQuick
import QtQuick.Layouts
import qs.config
import qs.theme
import qs.services
import qs.components

Panel {
    id: root
    title: "notifications"
    shortcut: "super n"
    implicitWidth: Theme.panelRegular
    keys: [["1-9", "open"], ["x", "dismiss focused"], ["X", "clear all"], ["d", "dnd"]]

    Entry {
        key: "d"
        icon: Config.doNotDisturb ? "bell-off" : "bell"
        label: "Do not disturb"
        chip: Config.doNotDisturb ? 1 : 0
        onActivated: Config.doNotDisturb = !Config.doNotDisturb
    }
    Entry {
        key: "X"
        icon: "x"
        label: "Clear all"
        visible: Notifs.count > 0
        onActivated: Notifs.clear()
    }
    Rectangle {
        Layout.fillWidth: true
        Layout.topMargin: 4
        Layout.bottomMargin: 4
        implicitHeight: 1
        color: Colors.rule
    }
    Label {
        visible: Notifs.count === 0
        Layout.fillWidth: true
        Layout.margins: 12
        text: "Nothing new."
        color: Colors.faint
        horizontalAlignment: Text.AlignHCenter
    }
    Repeater {
        model: Notifs.history.slice(0, 9)
        Item {
            id: card
            required property var modelData
            required property int index
            readonly property string key: String(index + 1)
            property bool focused: false
            readonly property var live: Notifs.lookup(modelData.id)
            readonly property bool critical: modelData.urgency === 2
            Layout.fillWidth: true
            implicitHeight: col.implicitHeight + 16
            function dismiss() {
                Notifs.remove(modelData.id);
            }
            function activate() {
                const action = live?.actions?.find(a => a.identifier === "default") ?? live?.actions?.[0];
                if (action)
                    action.invoke();
                Notifs.remove(modelData.id);
            }
            Rectangle {
                anchors.fill: parent
                radius: Theme.radiusRow
                color: mouse.containsMouse ? Colors.layer2 : "transparent"
                border.width: card.focused ? Theme.focusWidth : 0
                border.color: Colors.accent
            }
            RowLayout {
                anchors.fill: parent
                anchors.margins: 8
                anchors.leftMargin: 10
                spacing: 10
                KeyChip {
                    key: card.key
                    Layout.alignment: Qt.AlignTop
                }
                ColumnLayout {
                    id: col
                    Layout.fillWidth: true
                    spacing: 2
                    RowLayout {
                        Layout.fillWidth: true
                        Label {
                            Layout.fillWidth: true
                            text: (card.modelData.appName || "notification") + (card.modelData.summary ? " · " + card.modelData.summary : "")
                            font.weight: Font.DemiBold
                            color: card.critical ? Colors.red : Colors.ink
                        }
                        Label {
                            text: Qt.formatTime(new Date(card.modelData.time), "HH:mm")
                            mono: true
                            font.pixelSize: Theme.textHint
                            color: Colors.faint
                        }
                    }
                    Label {
                        Layout.fillWidth: true
                        visible: text !== ""
                        text: card.modelData.body
                        color: Colors.dim
                        wrapMode: Text.Wrap
                        maximumLineCount: 3
                        font.pixelSize: Theme.textSmall + 1
                    }
                }
            }
            MouseArea {
                id: mouse
                anchors.fill: parent
                hoverEnabled: true
                acceptedButtons: Qt.LeftButton | Qt.MiddleButton
                cursorShape: Qt.PointingHandCursor
                onClicked: m => m.button === Qt.MiddleButton ? Notifs.remove(card.modelData.id) : card.activate()
            }
        }
    }
}
