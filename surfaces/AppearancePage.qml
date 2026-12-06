pragma ComponentBehavior: Bound
import QtQuick
import QtQuick.Controls
import QtQuick.Layouts
import Qt.labs.folderlistmodel
import Quickshell.Widgets
import qs.config
import qs.theme
import qs.services
import qs.components

ColumnLayout {
    id: root
    width: 660
    spacing: 12

    component Section: Label {
        Layout.topMargin: 4
        Layout.leftMargin: 4
        color: Colors.dim
        font.pixelSize: Theme.textSmall
        font.weight: Font.DemiBold
    }

    PageHeader {
        Layout.fillWidth: true
        visible: extraCount > 0
    }

    // A row of choices; the selected one takes the accent.
    component Choice: Rectangle {
        id: choice
        required property string label
        required property bool selected
        signal picked
        implicitHeight: 34
        implicitWidth: choiceText.implicitWidth + 28
        radius: Theme.radiusRow
        color: selected ? Colors.accent : choiceMouse.containsMouse ? Colors.layer3 : Colors.layer2
        Behavior on color {
            ColorAnimation {
                duration: Motion.fast2
            }
        }
        Label {
            id: choiceText
            anchors.centerIn: parent
            text: choice.label
            color: choice.selected ? Colors.onAccent : Colors.ink
        }
        MouseArea {
            id: choiceMouse
            anchors.fill: parent
            hoverEnabled: true
            cursorShape: Qt.PointingHandCursor
            onClicked: choice.picked()
        }
    }

    Section {
        text: "Theme · colours come from the wallpaper"
    }
    RowLayout {
        Layout.fillWidth: true
        spacing: 8
        Repeater {
            model: [["dark", "Dark"], ["light", "Light"]]
            Choice {
                required property var modelData
                label: modelData[1]
                selected: Config.mode === modelData[0]
                onPicked: Config.mode = modelData[0]
            }
        }
        Item {
            Layout.fillWidth: true
        }
        Repeater {
            model: [Colors.ground, Colors.layer2, Colors.layer3, Colors.accent, Colors.red, Colors.green, Colors.yellow]
            Rectangle {
                required property color modelData
                implicitWidth: 22
                implicitHeight: 22
                radius: 11
                color: modelData
            }
        }
    }

    RowLayout {
        Layout.fillWidth: true
        Section {
            text: "Wallpaper"
            Layout.fillWidth: true
        }
        TextBox {
            id: folder
            Layout.preferredWidth: 330
            implicitHeight: 34
            icon: "󰉋"
            font.pixelSize: Theme.textSmall + 1
            text: Config.wallpaperDirectory
            placeholderText: "Wallpaper folder · Enter"
            onAccepted: Config.wallpaperDirectory = text
        }
    }
    FolderListModel {
        id: images
        folder: "file://" + Config.wallpaperDirectory
        nameFilters: ["*.png", "*.jpg", "*.jpeg", "*.webp", "*.avif", "*.PNG", "*.JPG"]
        showDirs: false
    }
    GridView {
        id: grid
        Layout.fillWidth: true
        Layout.preferredHeight: Math.min(2, Math.ceil(count / 4)) * cellHeight || 60
        clip: true
        cellWidth: width / 4
        cellHeight: cellWidth * 0.62
        model: images
        boundsBehavior: Flickable.StopAtBounds
        ScrollBar.vertical: ScrollBar {
            policy: ScrollBar.AsNeeded
        }
        delegate: Item {
            id: tile
            required property string filePath
            required property url fileUrl
            width: grid.cellWidth
            height: grid.cellHeight
            readonly property bool current: Config.wallpaper === filePath
            ClippingRectangle {
                anchors.fill: parent
                anchors.margins: 4
                radius: tile.current ? Theme.radiusPanel : Theme.radiusChip
                color: Colors.layer3
                border.width: tile.current ? 3 : 0
                border.color: Colors.accent
                Behavior on radius {
                    Anim {
                        duration: Motion.moderate1
                    }
                }
                Image {
                    anchors.fill: parent
                    source: tile.fileUrl
                    fillMode: Image.PreserveAspectCrop
                    asynchronous: true
                    sourceSize.width: 240
                    sourceSize.height: 150
                    scale: hover.hovered ? 1.06 : 1
                    Behavior on scale {
                        Anim {}
                    }
                }
                HoverHandler {
                    id: hover
                    cursorShape: Qt.PointingHandCursor
                }
                TapHandler {
                    onTapped: Config.wallpaper = tile.filePath
                }
            }
        }
        Label {
            anchors.centerIn: parent
            visible: images.count === 0
            text: "No images in this folder"
            color: Colors.dim
        }
    }

    Section {
        text: "Shell"
    }
    RowLayout {
        Layout.fillWidth: true
        spacing: 12
        Glyph {
            text: "󰂵"
            size: 18
            color: Colors.dim
        }
        Label {
            text: "Panel opacity"
        }
        LevelSlider {
            Layout.fillWidth: true
            implicitHeight: 32
            icon: ""
            value: (Config.panelOpacity - 0.3) / 0.7
            onMoved: v => Config.panelOpacity = Math.round((0.3 + v * 0.7) * 100) / 100
        }
    }
    RowLayout {
        Layout.fillWidth: true
        spacing: 12
        Glyph {
            text: "󰕮"
            size: 18
            color: Colors.dim
        }
        Label {
            text: "Bar opacity"
        }
        LevelSlider {
            Layout.fillWidth: true
            implicitHeight: 32
            icon: ""
            value: Config.barOpacity
            onMoved: v => Config.barOpacity = Math.round(v * 100) / 100
        }
    }
    RowLayout {
        Layout.fillWidth: true
        spacing: 8
        Label {
            Layout.fillWidth: true
            text: "Bar style"
        }
        Repeater {
            model: [["auto", "Auto (band in monocle)"], ["float", "Floating"], ["band", "Band"]]
            Choice {
                required property var modelData
                label: modelData[1]
                selected: Config.barStyle === modelData[0]
                onPicked: Config.barStyle = modelData[0]
            }
        }
    }
    GridLayout {
        Layout.fillWidth: true
        columns: 2
        columnSpacing: 24
        rowSpacing: 10
        SettingRow {
            Layout.fillWidth: true
            icon: "󰥔"
            label: "24-hour clock"
            checked: Config.use24Hour
            onToggled: Config.use24Hour = !Config.use24Hour
        }
        SettingRow {
            Layout.fillWidth: true
            icon: "󰍛"
            label: "Stats in bar"
            checked: Config.showStats
            onToggled: Config.showStats = !Config.showStats
        }
        SettingRow {
            Layout.fillWidth: true
            icon: "󰌾"
            label: "Auto lock"
            sublabel: "After " + Math.round(Config.lockTimeout / 60) + " min idle"
            checked: Config.idleLock
            onToggled: Config.idleLock = !Config.idleLock
        }
    }
}
