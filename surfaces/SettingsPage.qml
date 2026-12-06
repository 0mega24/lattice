pragma ComponentBehavior: Bound
import QtQuick
import QtQuick.Layouts
import qs.config
import qs.theme
import qs.services
import qs.components

// Less frequent settings, behind the cog in quick settings.
ColumnLayout {
    id: root
    width: 400
    spacing: 8

    component Row: Rectangle {
        default property alias content: inner.data
        Layout.fillWidth: true
        implicitHeight: 52
        radius: height / 2
        color: Colors.layer2
        Item {
            id: inner
            anchors.fill: parent
            anchors.leftMargin: 14
            anchors.rightMargin: 12
        }
    }

    PageHeader {
        Layout.fillWidth: true
        visible: extraCount > 0
    }

    ListRow {
        Layout.fillWidth: true
        icon: "󰍹"
        title: "Displays"
        subtitle: "Arrange screens, resolution and scale"
        color: Colors.layer2
        onClicked: ShellState.settingsTab = 2
        Glyph {
            text: "󰅂"
            size: 16
            color: Colors.dim
        }
    }
    Row {
        SettingRow {
            anchors.fill: parent
            icon: "󰖔"
            label: "Night light"
            sublabel: Extras.hasWlsunset ? "Warmer colours, " + Config.nightLightTemp + " K" : "Install wlsunset to use this"
            checked: Config.nightLight
            enabled: Extras.hasWlsunset
            onToggled: Config.nightLight = !Config.nightLight
        }
    }
    LevelSlider {
        Layout.fillWidth: true
        visible: Config.nightLight && Extras.hasWlsunset
        icon: "󰔄"
        showValue: false
        // 2500 K (very warm) to 5500 K (barely warm).
        value: (Config.nightLightTemp - 2500) / 3000
        onMoved: v => Config.nightLightTemp = Math.round((2500 + v * 3000) / 100) * 100
    }
    Row {
        SettingRow {
            anchors.fill: parent
            icon: "󰌌"
            label: "On-screen keyboard"
            sublabel: Extras.hasWtype ? "For the touchscreen" : "Install wtype to use this"
            checked: Extras.keyboard
            enabled: Extras.hasWtype
            onToggled: Extras.keyboard = !Extras.keyboard
        }
    }
    Row {
        SettingRow {
            anchors.fill: parent
            icon: "󰌾"
            label: "Lock automatically"
            sublabel: "After " + Math.round(Config.lockTimeout / 60) + " min idle"
            checked: Config.idleLock
            onToggled: Config.idleLock = !Config.idleLock
        }
    }
    Row {
        SettingRow {
            anchors.fill: parent
            icon: "󰍛"
            label: "CPU and memory in the bar"
            checked: Config.showStats
            onToggled: Config.showStats = !Config.showStats
        }
    }
    Row {
        SettingRow {
            anchors.fill: parent
            icon: "󰥔"
            label: "24-hour clock"
            checked: Config.use24Hour
            onToggled: Config.use24Hour = !Config.use24Hour
        }
    }
    ActionButton {
        Layout.fillWidth: true
        icon: "󰶐"
        text: Extras.hasWlopm ? "Turn screens off" : "Turn screens off (install wlopm)"
        enabled: Extras.hasWlopm
        onClicked: {
            ShellState.close();
            Extras.screenOff();
        }
    }
}
