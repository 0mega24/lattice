import QtQuick
import QtQuick.Effects

Rectangle {
    id: root

    property var modes: []
    property string mode: "region"
    property bool tempActive: false
    property bool editActive: false
    property var theme: null
    property real tabItemSize: 116
    // Lattice: room after the tabs for the keys that have no tab.
    readonly property real hintWidth: hints.implicitWidth + 24
    property real targetMenuWidth: (modes.length - (editActive ? 1 : 0) - (tempActive ? 1 : 0)) * tabItemSize + 8 + hintWidth

    signal modeSelected(string mode)
    signal tempToggled
    signal editToggled

    // Lattice: a panel of the shell (r12, no outline, a soft shadow).
    height: 44
    width: targetMenuWidth
    radius: 12
    color: theme ? theme.barBackground : "transparent"
    layer.enabled: true
    layer.effect: MultiEffect {
        shadowEnabled: true
        shadowColor: "#99000000"
        shadowBlur: 0.8
        shadowVerticalOffset: 4
    }

    Rectangle {
        id: highlight

        width: root.tabItemSize
        height: parent.height - 8
        y: 4
        radius: 8 // concentric: the bar's 12 minus the 4 px inset
        color: theme ? theme.accent : "transparent"
        x: 4 + (root.modes.slice(0, root.modes.indexOf(root.mode)).filter(m => {
                if (m === "edit")
                    return !root.editActive;

                if (m === "temp")
                    return !root.tempActive;

                return true;
            }).length * root.tabItemSize)

        Behavior on x {
            SpringAnimation {
                spring: 4
                damping: 0.25
                mass: 1
            }
        }
    }

    Row {
        anchors.fill: parent
        anchors.margins: 4

        Repeater {
            model: root.modes

            Item {
                id: tabItem

                property bool isTemp: modelData === "temp"
                property bool isEdit: modelData === "edit"
                property bool collapsed: (isTemp && root.tempActive) || (isEdit && root.editActive)

                width: collapsed ? 0 : root.tabItemSize
                height: root.height - 8
                visible: width > 0

                MouseArea {
                    anchors.fill: parent
                    hoverEnabled: true
                    cursorShape: Qt.PointingHandCursor
                    onClicked: {
                        if (modelData === "temp")
                            root.tempToggled();
                        else if (modelData === "edit")
                            root.editToggled();
                        else
                            root.modeSelected(modelData);
                    }
                }

                Row {
                    anchors.centerIn: parent
                    spacing: 8
                    opacity: tabItem.collapsed ? 0 : 1
                    Behavior on opacity {
                        NumberAnimation {
                            duration: 150
                        }
                    }
                    Text {
                        anchors.verticalCenter: parent.verticalCenter
                        text: {
                            const icons = {
                                "region": "󰒉",
                                "window": "󱂬",
                                "temp": "󰅇",
                                "edit": "󰏫"
                            };
                            const labels = {
                                "region": "Region",
                                "window": "Window",
                                "temp": "Temp",
                                "edit": "Edit"
                            };
                            return icons[modelData] + "  " + labels[modelData];
                        }
                        color: (modelData === "temp" || modelData === "edit") ? (theme ? theme.barText : "white") : (root.mode === modelData ? (theme ? theme.accentText : "black") : (theme ? theme.barText : "white"))
                        font.weight: (modelData === "temp" || modelData === "edit") ? Font.Medium : (root.mode === modelData ? Font.Bold : Font.Medium)
                        font.pixelSize: 14
                        font.family: "0xProto Nerd Font Propo"
                    }
                    // Lattice: the key for this tab, as a chip.
                    KeyChip {
                        anchors.verticalCenter: parent.verticalCenter
                        key: ({
                                region: "r",
                                window: "w",
                                temp: "t",
                                edit: "e"
                            })[modelData] ?? ""
                        active: root.mode === modelData
                        theme: root.theme
                    }
                }

                Behavior on width {
                    SpringAnimation {
                        spring: 4
                        damping: 0.25
                        mass: 1
                    }
                }
            }
        }
    }

    // Lattice: the keys without a tab.
    Row {
        id: hints
        anchors.right: parent.right
        anchors.rightMargin: 12
        anchors.verticalCenter: parent.verticalCenter
        spacing: 6
        KeyChip {
            key: "s"
            theme: root.theme
        }
        Text {
            text: "screen"
            color: root.theme ? root.theme.barText : "white"
            opacity: 0.7
            font.family: "0xProto Nerd Font Mono"
            font.pixelSize: 11
            anchors.verticalCenter: parent.verticalCenter
        }
        KeyChip {
            key: "esc"
            theme: root.theme
        }
    }

    Behavior on width {
        SpringAnimation {
            spring: 4
            damping: 0.25
            mass: 1
        }
    }
}
