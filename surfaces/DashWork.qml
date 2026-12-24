pragma ComponentBehavior: Bound
import QtQuick
import QtQuick.Controls
import Quickshell
import Quickshell.Io
import qs.config
import qs.theme
import qs.services
import qs.components

// Work: the agents and machines of herdr, what bd says is ready in Config.workRepos, and the notes, saved to Config.notesFile.
Item {
    id: root
    property var panel
    readonly property real k: Config.textScale

    readonly property Component folded: DashFold {
        id: fold
        name: Work.agents.length > 0 ? Tr.t("work.working") : Tr.t("work.ready")
        large: Work.agents.length > 0 ? Work.working : Work.ready.length
        readonly property real line: 32 * root.k
        readonly property int rows: Math.floor((room - 20 * root.k) / line)
        readonly property int agents: Math.min(Work.agents.length, Math.max(rows - Math.min(4, Work.ready.length), 4))
        Item {
            width: 1
            height: 8 * root.k
        }
        Repeater {
            model: fold.agents
            DashAgent {
                required property int index
                agent: Work.agents[index]
                says: false
            }
        }
        Item {
            width: 1
            height: 8 * root.k
        }
        Repeater {
            model: Math.min(Work.ready.length, fold.rows - fold.agents)
            DashTask {
                required property int index
                task: Work.ready[index]
                says: false
            }
        }
    }

    readonly property Component opened: Item {
        id: sheet
        Uses {
            on: true
            count: by => Work.readers += by
        }
        readonly property real between: 40 * root.k
        // Three columns, or on a narrow screen the agents above what is ready.
        readonly property bool three: width > 760 * root.k
        readonly property real column: three ? (width - 2 * between) * 0.3 : (width - between) * 0.55
        readonly property real below: head.height + 8 * root.k
        readonly property real tall: height - below
        function handleKey(event) {
            const down = event.key === Qt.Key_Down || event.key === Qt.Key_J, up = event.key === Qt.Key_Up || event.key === Qt.Key_K;
            if (down || up) {
                agents.step(down ? 1 : -1);
                ready.step(down ? 1 : -1);
            } else if (event.key === Qt.Key_E || event.key === Qt.Key_Return || event.key === Qt.Key_Enter)
                notes.forceActiveFocus();
            else
                return false;
            return true;
        }
        DashHead {
            id: head
            name: Tr.t("dash.Work")
            about: Tr.t("work.about", {
                working: Work.working,
                ready: Work.ready.length
            })
        }
        Item {
            id: first
            y: sheet.below
            width: sheet.column
            height: sheet.three ? sheet.tall : Math.min(sheet.tall * 0.55, (Work.agents.length * 32 + 28) * root.k + around.height + 12)
            Title {
                id: agentsTitle
                text: Work.agents.length > 0 ? Tr.t("work.agents") : Tr.t("work.noAgents")
            }
            DashScroll {
                id: agents
                y: agentsTitle.height
                width: parent.width
                height: parent.height - y - around.height - 8
                Repeater {
                    model: Work.agents
                    DashAgent {
                        required property var modelData
                        agent: modelData
                    }
                }
            }
            // The machines; one that is not there is red.
            Upright {
                id: around
                y: parent.height - height
                height: machines.height
                Flow {
                    id: machines
                    width: parent.width
                    spacing: 12 * root.k
                    Repeater {
                        model: Work.machines
                        DashText {
                            required property var modelData
                            width: Math.min(implicitWidth, machines.width)
                            text: modelData.name
                            color: modelData.state === "connected" ? Colors.glassDim : Colors.red
                        }
                    }
                }
            }
        }
        Item {
            x: sheet.three ? sheet.column + sheet.between : 0
            y: sheet.three ? sheet.below : first.y + first.height + 6 * root.k
            width: sheet.column
            height: sheet.height - y
            Title {
                id: readyTitle
                text: Config.workRepos.length > 0 ? Tr.t("work.Ready") : Tr.t("work.noRepos")
            }
            DashScroll {
                id: ready
                y: readyTitle.height
                width: parent.width
                height: parent.height - y
                Repeater {
                    model: Work.ready.slice(0, 30)
                    DashTask {
                        required property var modelData
                        task: modelData
                    }
                }
            }
        }
        Item {
            x: sheet.three ? 2 * (sheet.column + sheet.between) : sheet.column + sheet.between
            y: sheet.below
            width: sheet.width - x
            height: sheet.tall
            Title {
                id: notesTitle
                text: Tr.t("work.notes") + (ShellState.altHeld ? "  e" : "")
            }
            Upright {
                y: notesTitle.height
                height: parent.height - y
                ScrollView {
                    anchors.fill: parent
                    TextArea {
                        id: notes
                        color: Colors.glassInk
                        font.family: Theme.faces.words.family
                        font.weight: Theme.faces.words.weight
                        font.variableAxes: Theme.faces.words.axes
                        font.pixelSize: Math.round(Config.controlsText * root.k)
                        wrapMode: TextEdit.Wrap
                        selectionColor: Colors.glassChosen
                        selectedTextColor: Colors.glassInk
                        background: null
                        padding: 0
                        topPadding: 4
                        placeholderText: Tr.t("work.todo")
                        placeholderTextColor: Colors.glassFaint
                        // Escape leaves the notes first, and then the dashboard.
                        Keys.onEscapePressed: root.panel.keysBack()
                        onTextChanged: if (activeFocus)
                            later.restart()
                    }
                }
            }
        }
        FileView {
            id: file
            path: Config.notesFile.replace(/^~/, Quickshell.env("HOME"))
            printErrors: false
            onLoaded: if (!notes.activeFocus)
                notes.text = text()
        }
        function save() {
            later.stop();
            Quickshell.execDetached(["mkdir", "-p", file.path.replace(/\/[^/]*$/, "")]);
            file.setText(notes.text);
        }
        Timer {
            id: later
            interval: 600
            onTriggered: sheet.save()
        }
        // What was just typed is not lost when it closes or folds.
        readonly property bool stays: ShellState.panel === "dashboard" && root.panel.open === "work"
        onStaysChanged: if (!stays && later.running)
            save()
    }
    component Title: Upright {
        property alias text: words.text
        height: Math.round(28 * root.k)
        DashText {
            id: words
            width: parent.width
            height: parent.height
            color: Colors.glassFaint
        }
    }
}
