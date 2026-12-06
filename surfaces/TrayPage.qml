pragma ComponentBehavior: Bound
import QtQuick
import QtQuick.Layouts
import Quickshell
import qs.config
import qs.theme
import qs.services
import qs.components

// Tray menus render inside the popout (no native popup surfaces). Submenus
// slide in as their own level with a back button.
ColumnLayout {
    id: root
    width: 300
    spacing: 4
    property var stack: [ShellState.trayItem?.menu]
    readonly property var menu: stack[stack.length - 1]

    QsMenuOpener {
        id: opener
        menu: root.menu
    }
    RowLayout {
        Layout.fillWidth: true
        IconButton {
            visible: root.stack.length > 1
            icon: "󰁍"
            implicitWidth: 30
            implicitHeight: 30
            onClicked: root.stack = root.stack.slice(0, -1)
        }
        Label {
            Layout.fillWidth: true
            Layout.leftMargin: 6
            text: root.stack.length > 1 ? root.menu?.text ?? "" : ShellState.trayItem?.tooltipTitle || ShellState.trayItem?.title || "Menu"
            font.weight: Font.DemiBold
            font.pixelSize: Theme.textLarge
        }
    }
    Repeater {
        model: opener.children
        Item {
            id: entry
            required property var modelData
            Layout.fillWidth: true
            implicitHeight: modelData.isSeparator ? 9 : 36
            Rectangle {
                visible: entry.modelData.isSeparator
                anchors.centerIn: parent
                width: parent.width - 16
                height: 1
                color: Colors.rule
            }
            Rectangle {
                visible: !entry.modelData.isSeparator
                anchors.fill: parent
                radius: height / 2
                color: "transparent"
                opacity: entry.modelData.enabled ? 1 : 0.5
                StateLayer {
                    enabled: entry.modelData.enabled
                    onClicked: {
                        if (entry.modelData.hasChildren) {
                            root.stack = root.stack.concat([entry.modelData]);
                        } else {
                            entry.modelData.triggered();
                            ShellState.close();
                        }
                    }
                }
                RowLayout {
                    anchors.fill: parent
                    anchors.leftMargin: 10
                    anchors.rightMargin: 10
                    spacing: 10
                    Glyph {
                        visible: entry.modelData.buttonType !== QsMenuButtonType.None
                        text: entry.modelData.checkState === Qt.Checked ? (entry.modelData.buttonType === QsMenuButtonType.RadioButton ? "󰐾" : "󰄵") : (entry.modelData.buttonType === QsMenuButtonType.RadioButton ? "󰄯" : "󰄱")
                        size: 16
                        color: Colors.accent
                    }
                    Image {
                        visible: entry.modelData.icon.length > 0
                        source: entry.modelData.icon
                        sourceSize.width: 16
                        sourceSize.height: 16
                    }
                    Label {
                        Layout.fillWidth: true
                        text: entry.modelData.text.replace(/_(?!_)/g, "")
                    }
                    Glyph {
                        visible: entry.modelData.hasChildren
                        text: "󰅂"
                        size: 16
                        color: Colors.dim
                    }
                }
            }
        }
    }
}
