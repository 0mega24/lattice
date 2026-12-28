pragma ComponentBehavior: Bound
import QtQuick
import Quickshell
import qs.config
import qs.theme
import qs.services
import qs.components

// What was told, newest first. One message is open, with all of its words and what can be done with it.
Column {
    id: root
    property var panel
    spacing: 2
    property int at: Notifs.history[0]?.id ?? -1
    // One alone has its own way out.
    readonly property bool clears: Notifs.count > 1
    // Before the letters of the switches: `c` is keep awake there, also for a second press when the list is empty.
    function handleKey(event) {
        if (event.text !== "c" || event.modifiers & (Qt.ControlModifier | Qt.AltModifier))
            return false;
        Notifs.clear();
        return true;
    }
    function ago(time) {
        const m = Math.floor((Clock.date.getTime() - time) / 60000);
        return m < 1 ? Tr.t("time.now") : m < 60 ? Tr.t("time.minutes", {
            n: m
        }) : Tr.date(new Date(time), m < 1200 ? "HH:mm" : "ddd HH:mm");
    }
    RibbonRow {
        panel: root.panel
        visible: Notifs.count === 0
        told: true
        words: Config.doNotDisturb ? Tr.t("notifications.silent") : Tr.t("notifications.none")
    }
    Repeater {
        // Keeps the rows that stay: an array makes all of them again for each change.
        model: ScriptModel {
            values: Notifs.history
        }
        Item {
            id: one
            required property var modelData
            required property int index
            readonly property string key: index < 9 ? String(index + 1) : ""
            readonly property bool open: modelData.id === root.at
            readonly property bool focused: root.panel.chosen === one
            readonly property bool drops: true
            readonly property var live: Notifs.lookup(modelData.id)
            readonly property var acts: (live?.actions ?? []).filter(a => a.identifier !== "default")
            readonly property bool critical: modelData.urgency === 2
            onFocusedChanged: if (focused)
                root.at = modelData.id
            // The first press opens it, the second does what the program wants with it, or folds it.
            function activate() {
                if (!open) {
                    root.at = modelData.id;
                    return;
                }
                const act = live?.actions?.find(a => a.identifier === "default") ?? live?.actions?.[0];
                if (!act) {
                    root.at = -1;
                    return;
                }
                act.invoke();
                Notifs.remove(modelData.id);
            }
            function dismiss() {
                Notifs.remove(modelData.id);
            }
            width: root.width
            height: open ? body.y + body.height + (deeds.visible ? deeds.height + 6 : 0) + 14 : Math.round(62 * Config.textScale)
            clip: grow.running
            Behavior on height {
                Glide {
                    id: grow
                }
            }
            Rectangle {
                anchors.fill: parent
                radius: Theme.radiusBar
                color: one.open ? Colors.glassChosen : Colors.alpha(Colors.accent, hand.containsMouse ? 0.16 : 0)
                Behavior on color {
                    Tint {}
                }
            }
            MouseArea {
                id: hand
                anchors.fill: parent
                hoverEnabled: true
                acceptedButtons: Qt.LeftButton | Qt.MiddleButton
                cursorShape: Qt.PointingHandCursor
                onClicked: m => m.button === Qt.MiddleButton ? one.dismiss() : one.activate()
            }
            Item {
                x: 14
                y: 12
                width: 24
                height: 24
                AppIcon {
                    id: face
                    visible: source !== "" && !mark.visible
                    source: Notifs.icon(one.modelData) || Spaces.iconOf(one.modelData.appName)
                    size: 24
                }
                Icon {
                    anchors.centerIn: parent
                    visible: face.source === "" && !mark.visible
                    name: one.modelData.sign ?? "bell"
                    size: 20
                    color: one.critical ? Colors.red : Colors.glassBright
                }
                Label {
                    id: mark
                    use: "key"
                    anchors.centerIn: parent
                    visible: ShellState.altHeld && one.key !== ""
                    text: one.key
                    font.pixelSize: root.panel.letters
                    color: Colors.glassBright
                }
            }
            Label {
                id: who
                x: 52
                y: 10
                height: 21
                width: Math.min(implicitWidth, parent.width - x - when.width - 26)
                text: one.modelData.summary || one.modelData.appName || Tr.t("notifications.untitled")
                textFormat: Text.PlainText
                maximumLineCount: 1
                weight: Font.Bold
                font.pixelSize: root.panel.letters
                color: one.critical ? Colors.red : Colors.glassInk
            }
            Label {
                id: when
                x: who.x + who.width + 12
                y: 10
                height: 21
                // Who says it, where that is not its title already.
                text: [one.modelData.summary && !one.modelData.sign ? one.modelData.appName : "", root.ago(one.modelData.time)].filter(w => w).join(", ")
                maximumLineCount: 1
                textFormat: Text.PlainText
                font.pixelSize: root.panel.letters
                color: one.open ? Colors.glassDim : Colors.glassFaint
            }
            Label {
                id: body
                x: 52
                y: 31
                width: parent.width - x - 14
                text: one.modelData.body
                textFormat: Text.PlainText
                wrapMode: one.open ? Text.Wrap : Text.NoWrap
                maximumLineCount: one.open ? 14 : 1
                font.pixelSize: root.panel.letters
                color: one.open ? Colors.glassInk : Colors.glassDim
            }
            Flow {
                id: deeds
                visible: one.open
                x: 52
                y: body.y + body.height + 8
                width: parent.width - x - 14
                spacing: 20
                Repeater {
                    model: one.acts.map(a => [a.text, () => {
                                a.invoke();
                                Notifs.remove(one.modelData.id);
                            }]).concat([[Tr.t("notifications.dismiss"), () => one.dismiss()]])
                    Label {
                        required property var modelData
                        height: 24
                        text: modelData[0]
                        weight: Font.Bold
                        font.pixelSize: root.panel.letters
                        color: deed.containsMouse ? Colors.glassInk : Colors.glassBright
                        MouseArea {
                            id: deed
                            anchors.fill: parent
                            anchors.margins: -6
                            hoverEnabled: true
                            cursorShape: Qt.PointingHandCursor
                            onClicked: parent.modelData[1]()
                        }
                    }
                }
            }
        }
    }
}
