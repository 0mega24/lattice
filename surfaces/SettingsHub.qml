pragma ComponentBehavior: Bound
import QtQuick
import QtQuick.Layouts
import qs.config
import qs.theme
import qs.components

// One window for every setting: tabs on top, the page below. The frame
// morphs to each page's size (PanelHost). 1-3 or Tab switch tabs.
Item {
    id: root
    readonly property var tabs: [["General", generalC], ["Appearance", appearanceC], ["Displays", displaysC]]

    implicitWidth: Math.max(tabRow.implicitWidth, page.item?.width ?? 0) + 2 * Theme.pad
    implicitHeight: tabRow.implicitHeight + Theme.pad + (page.item?.implicitHeight ?? page.item?.height ?? 0) + 2 * Theme.pad

    function handleKey(event) {
        const last = tabs.length - 1;
        const k = event.key;
        if (k === Qt.Key_Tab)
            ShellState.settingsTab = (ShellState.settingsTab + 1) % tabs.length;
        else if (k === Qt.Key_Backtab)
            ShellState.settingsTab = (ShellState.settingsTab + last) % tabs.length;
        else if (k >= Qt.Key_1 && k <= Qt.Key_1 + last && !(event.modifiers & Qt.ShiftModifier))
            ShellState.settingsTab = k - Qt.Key_1;
        else
            return false;
        return true;
    }

    Row {
        id: tabRow
        x: Theme.pad
        y: Theme.pad
        spacing: Theme.mini
        Repeater {
            model: root.tabs
            Rectangle {
                id: tab
                required property var modelData
                required property int index
                readonly property bool current: ShellState.settingsTab === index
                implicitWidth: tabContent.implicitWidth + 24
                implicitHeight: 32
                radius: Theme.radiusRow
                color: current ? Colors.selected : tabMouse.containsMouse ? Colors.layer2 : "transparent"
                Behavior on color {
                    ColorAnimation {
                        duration: Motion.fast2
                    }
                }
                Row {
                    id: tabContent
                    anchors.centerIn: parent
                    spacing: 8
                    KeyChip {
                        key: String(tab.index + 1)
                        active: tab.current
                        anchors.verticalCenter: parent.verticalCenter
                    }
                    Label {
                        text: tab.modelData[0]
                        font.weight: tab.current ? Font.DemiBold : Font.Normal
                        anchors.verticalCenter: parent.verticalCenter
                    }
                }
                MouseArea {
                    id: tabMouse
                    anchors.fill: parent
                    hoverEnabled: true
                    cursorShape: Qt.PointingHandCursor
                    onClicked: ShellState.settingsTab = tab.index
                }
            }
        }
    }
    Loader {
        id: page
        x: Theme.pad
        y: tabRow.y + tabRow.height + Theme.pad
        sourceComponent: root.tabs[ShellState.settingsTab]?.[1] ?? null
    }
    Component {
        id: generalC
        SettingsPage {}
    }
    Component {
        id: appearanceC
        AppearancePage {}
    }
    Component {
        id: displaysC
        DisplaysPage {}
    }
}
