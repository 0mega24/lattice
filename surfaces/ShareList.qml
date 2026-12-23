pragma ComponentBehavior: Bound
import QtQuick
import QtQuick.Layouts
import qs.theme
import qs.services
import qs.components

// Network shares: connected, or asleep until something uses them. Never opened from here.
Flow {
    visible: SystemStats.hw.shares.length > 0
    spacing: 20
    Label {
        text: "Shares"
        color: Colors.faint
        font.pixelSize: Theme.textSmall + 1
    }
    Repeater {
        model: SystemStats.hw.shares
        Row {
            id: share
            required property var modelData
            spacing: 7
            Rectangle {
                anchors.verticalCenter: parent.verticalCenter
                width: 8
                height: 8
                radius: 2
                color: share.modelData.on ? Colors.green : Colors.faint
            }
            Label {
                text: share.modelData.name
                font.pixelSize: Theme.textSmall + 1
            }
            Label {
                text: share.modelData.on ? "connected" : "asleep"
                color: Colors.faint
                font.pixelSize: Theme.textSmall + 1
            }
        }
    }
}
