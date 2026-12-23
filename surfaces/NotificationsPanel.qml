pragma ComponentBehavior: Bound
import QtQuick
import QtQuick.Layouts
import qs.config
import qs.theme
import qs.services
import qs.components

Panel {
    id: root
    title: Notifs.count > 0 ? "notifications · " + Notifs.count : "notifications"
    shortcut: "super n"
    implicitWidth: Theme.panelRegular
    keys: (Notifs.count > 0 ? [["1-9", "open"], ["X", "clear all"]] : []).concat([["d", "quiet"], ["esc", "close"]])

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
    // Newest first, grouped by app: a heading per app, its notifications under
    // it. Keys 1-9 number the first nine rows in that order.
    readonly property var groups: {
        const out = [];
        for (const n of Notifs.history.slice(0, 9)) {
            const app = n.appName || "notification";
            let g = out.find(x => x.app === app);
            if (!g)
                out.push(g = {
                    app: app,
                    items: []
                });
            g.items.push(n);
        }
        let key = 1;
        for (const g of out)
            g.items = g.items.map(n => Object.assign({}, n, {
                    key: key++
                }));
        return out;
    }
    Repeater {
        model: root.groups
        ColumnLayout {
            id: group
            required property var modelData
            Layout.fillWidth: true
            spacing: 0
            RowLayout {
                Layout.fillWidth: true
                Layout.leftMargin: 10
                Layout.rightMargin: 10
                Layout.topMargin: 6
                Label {
                    Layout.fillWidth: true
                    text: group.modelData.app
                    color: Colors.dim
                    font.pixelSize: Theme.textSmall
                    weight: Font.DemiBold
                }
                Label {
                    visible: group.modelData.items.length > 1
                    text: group.modelData.items.length
                    font.pixelSize: Theme.textHint
                    color: Colors.faint
                }
            }
            Repeater {
                model: group.modelData.items
                Item {
                    id: card
                    required property var modelData
                    readonly property string key: String(modelData.key)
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
                    // Below the words, so the buttons of the app take their own clicks.
                    MouseArea {
                        id: mouse
                        anchors.fill: parent
                        hoverEnabled: true
                        acceptedButtons: Qt.LeftButton | Qt.MiddleButton
                        cursorShape: Qt.PointingHandCursor
                        onClicked: m => m.button === Qt.MiddleButton ? Notifs.remove(card.modelData.id) : card.activate()
                    }
                    RowLayout {
                        anchors.fill: parent
                        anchors.margins: 8
                        anchors.leftMargin: 10
                        anchors.rightMargin: 10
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
                                    text: card.modelData.summary || card.modelData.appName || "notification"
                                    weight: Font.DemiBold
                                    color: card.critical ? Colors.red : Colors.ink
                                }
                                Label {
                                    text: Qt.formatTime(new Date(card.modelData.time), "HH:mm")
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
                            // The app's own actions, besides the default one a click runs.
                            Flow {
                                Layout.fillWidth: true
                                Layout.topMargin: 4
                                visible: actions.count > 0
                                spacing: 6
                                Repeater {
                                    id: actions
                                    model: (card.live?.actions ?? []).filter(a => a.identifier !== "default")
                                    Button {
                                        required property var modelData
                                        text: modelData.text
                                        onClicked: {
                                            modelData.invoke();
                                            Notifs.remove(card.modelData.id);
                                        }
                                    }
                                }
                            }
                        }
                    }
                }
            }
        }
    }
}
