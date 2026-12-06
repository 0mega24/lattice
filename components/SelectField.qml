import QtQuick
import QtQuick.Controls
import qs.config
import qs.theme
import qs.services

ComboBox {
    id: root
    // Center the value and the list entries (compact pickers).
    property bool centered: false
    implicitHeight: 36
    font.family: Theme.sans
    font.pixelSize: Theme.textBody
    leftPadding: 12
    rightPadding: 30
    contentItem: Label {
        text: root.displayText
        verticalAlignment: Text.AlignVCenter
        horizontalAlignment: root.centered ? Text.AlignHCenter : Text.AlignLeft
        color: root.enabled ? Colors.ink : Colors.dim
    }
    background: Rectangle {
        radius: height / 2
        color: Colors.layer3
        border.width: root.visualFocus ? 1 : 0
        border.color: Colors.accent
    }
    indicator: Glyph {
        x: root.width - width - 12
        y: (root.height - height) / 2
        name: "chevron_right"
        rotation: root.popup.visible ? -90 : 90
        size: 16
        color: Colors.dim
    }
    delegate: ItemDelegate {
        required property var modelData
        required property int index
        width: ListView.view.width
        implicitHeight: 34
        leftPadding: 12
        rightPadding: 12
        highlighted: root.highlightedIndex === index
        contentItem: Label {
            text: root.textRole ? modelData[root.textRole] : modelData
            color: highlighted ? Colors.accent : Colors.ink
            verticalAlignment: Text.AlignVCenter
            horizontalAlignment: root.centered ? Text.AlignHCenter : Text.AlignLeft
        }
        background: Rectangle {
            color: parent.highlighted ? Colors.selected : "transparent"
            radius: height / 2
        }
    }
    popup: Popup {
        y: root.height + 4
        width: root.width
        implicitHeight: Math.min(contentItem.implicitHeight + 8, 280)
        padding: 4
        contentItem: ListView {
            clip: true
            implicitHeight: contentHeight
            model: root.popup.visible ? root.delegateModel : null
            currentIndex: root.highlightedIndex
            ScrollIndicator.vertical: ScrollIndicator {}
        }
        background: Rectangle {
            color: Colors.layer2
            // Concentric with the pill entries inside the padding.
            radius: 34 / 2 + 4
            border.width: 1
            border.color: Colors.rule
        }
    }
}
