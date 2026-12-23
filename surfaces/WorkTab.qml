pragma ComponentBehavior: Bound
import QtQuick
import QtQuick.Controls
import QtQuick.Layouts
import Quickshell
import Quickshell.Io
import qs.config
import qs.theme
import qs.services
import qs.components

// Dashboard work tab: agents and machines from herdr (`hc ls`), ready work
// from bd for Config.workRepos, and a notes pad saved to Config.notesFile.
// Polls only while the tab is shown.
RowLayout {
    id: root
    spacing: 12
    property var terminals: []
    property var machines: []
    property var ready: [] // [{repo, id, title, priority}]
    readonly property var agents: terminals.filter(t => t.agent === "claude-code" || t.agent === "codex")
    readonly property string notesPath: Config.notesFile.replace(/^~/, Quickshell.env("HOME"))

    component Card: Rectangle {
        // Concentric with the panel around it.
        radius: Theme.inner(Theme.radiusPanel, Theme.gap)
        color: Colors.layer2
    }
    component Head: Label {
        color: Colors.dim
        font.pixelSize: Theme.textSmall
        weight: Font.DemiBold
    }

    Timer {
        interval: 60000
        running: root.visible
        repeat: true
        triggeredOnStart: true
        onTriggered: {
            if (!herdr.running)
                herdr.running = true;
            if (!beads.running && Config.workRepos.length > 0)
                beads.running = true;
        }
    }
    Process {
        id: herdr
        command: ["hc", "ls"]
        stdout: StdioCollector {
            onStreamFinished: {
                try {
                    const data = JSON.parse(text);
                    root.terminals = data.terminals ?? [];
                    root.machines = data.machines ?? [];
                } catch (e) {
                    root.terminals = [];
                }
            }
        }
    }
    // One line of JSON per repo: {"repo": name, "items": [...]}
    Process {
        id: beads
        command: ["sh", "-c", 'for r in "$@"; do case "$r" in "~"*) d="$HOME${r#\\~}" ;; *) d="$r" ;; esac; printf \'{"repo":"%s","items":\' "$(basename "$d")"; (cd "$d" 2>/dev/null && bd --readonly --sandbox ready --json 2>/dev/null | tr -d "\\n") || printf "[]"; printf "}\\n"; done', "sh"].concat(Config.workRepos)
        stdout: StdioCollector {
            onStreamFinished: {
                const out = [];
                for (const line of text.split("\n")) {
                    try {
                        const r = JSON.parse(line);
                        for (const it of r.items ?? [])
                            out.push({
                                repo: r.repo,
                                id: it.id,
                                title: it.title,
                                priority: it.priority ?? 9
                            });
                    } catch (e) {}
                }
                out.sort((a, b) => a.priority - b.priority);
                root.ready = out;
            }
        }
    }

    Card {
        Layout.preferredWidth: 250
        Layout.fillHeight: true
        implicitHeight: 300
        ColumnLayout {
            anchors.fill: parent
            anchors.margins: 16
            spacing: 6
            Head {
                text: "agents · " + root.agents.filter(a => a.status === "working").length + " working"
            }
            Repeater {
                model: root.agents.slice(0, 8)
                RowLayout {
                    required property var modelData
                    Layout.fillWidth: true
                    spacing: 8
                    Rectangle {
                        implicitWidth: 7
                        implicitHeight: 7
                        radius: 4
                        color: parent.modelData.status === "working" ? Colors.accent : parent.modelData.status === "blocked" ? Colors.yellow : Colors.faint
                    }
                    Label {
                        Layout.fillWidth: true
                        text: parent.modelData.name || parent.modelData.where || parent.modelData.address
                        font.pixelSize: Theme.textSmall
                    }
                }
            }
            Item {
                Layout.fillHeight: true
            }
            Head {
                text: "machines"
            }
            Flow {
                Layout.fillWidth: true
                spacing: 6
                Repeater {
                    model: root.machines
                    Rectangle {
                        required property var modelData
                        implicitWidth: machineName.implicitWidth + 14
                        implicitHeight: 20
                        radius: Theme.radiusChip
                        color: modelData.state === "connected" ? Colors.layer3 : Colors.alpha(Colors.red, 0.2)
                        Label {
                            id: machineName
                            anchors.centerIn: parent
                            text: parent.modelData.name
                            font.pixelSize: Theme.textHint
                        }
                    }
                }
            }
        }
    }
    Card {
        Layout.preferredWidth: 260
        Layout.fillHeight: true
        ColumnLayout {
            anchors.fill: parent
            anchors.margins: 16
            spacing: 6
            Head {
                text: Config.workRepos.length > 0 ? "ready · " + root.ready.length : "ready · set workRepos in config.toml"
            }
            Repeater {
                model: root.ready.slice(0, 10)
                RowLayout {
                    required property var modelData
                    Layout.fillWidth: true
                    spacing: 8
                    Label {
                        text: "P" + parent.modelData.priority
                        font.pixelSize: Theme.textHint
                        color: parent.modelData.priority <= 1 ? Colors.yellow : Colors.faint
                    }
                    Label {
                        Layout.fillWidth: true
                        text: parent.modelData.title
                        font.pixelSize: Theme.textSmall
                    }
                    Label {
                        text: parent.modelData.repo
                        font.pixelSize: Theme.textHint
                        color: Colors.faint
                    }
                }
            }
            Item {
                Layout.fillHeight: true
            }
        }
    }
    Card {
        Layout.fillWidth: true
        Layout.preferredWidth: 1
        Layout.fillHeight: true
        clip: true
        ColumnLayout {
            anchors.fill: parent
            anchors.margins: 16
            spacing: 6
            Head {
                Layout.fillWidth: true
                text: "notes · " + Config.notesFile.split("/").pop()
                elide: Text.ElideRight
            }
            ScrollView {
                Layout.fillWidth: true
                Layout.fillHeight: true
                TextArea {
                    id: notes
                    color: Colors.ink
                    font.family: Theme.faces.code.family
                    font.weight: Theme.faces.code.weight
                    font.variableAxes: Theme.faces.code.axes
                    font.pixelSize: Theme.textSmall + 1
                    wrapMode: TextEdit.Wrap
                    selectionColor: Colors.selected
                    background: null
                    leftPadding: 0 // in line with the heading
                    rightPadding: 0
                    placeholderText: "- [ ] to do"
                    placeholderTextColor: Colors.faint
                    onTextChanged: if (activeFocus)
                        saveDelay.restart()
                }
            }
        }
    }
    FileView {
        id: notesFile
        path: root.notesPath
        printErrors: false
        onLoaded: if (!notes.activeFocus)
            notes.text = text()
    }
    Timer {
        id: saveDelay
        interval: 600
        onTriggered: {
            Quickshell.execDetached(["mkdir", "-p", root.notesPath.replace(/\/[^/]*$/, "")]);
            notesFile.setText(notes.text);
        }
    }
}
