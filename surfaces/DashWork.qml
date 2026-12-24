pragma ComponentBehavior: Bound
import QtQuick
import QtQuick.Controls
import Quickshell
import Quickshell.Io
import qs.config
import qs.theme
import qs.services
import qs.components

// Work: the agents and machines of herdr, what bd says is ready in Config.workRepos, and the notes, saved to Config.notesFile. Each
// heading says where its list comes from.
Item {
    id: root
    property var panel
    readonly property real k: Config.textScale

    readonly property Component folded: DashFold {
        id: fold
        name: !Work.there ? Tr.t("work.notes") : Work.agents.length > 0 ? Tr.t("work.working") : Tr.t("work.ready")
        large: !Work.there ? lines.length : Work.agents.length > 0 ? Work.working : Work.ready.length
        readonly property real line: 32 * root.k
        readonly property int rows: Math.floor((room - 20 * root.k) / line)
        readonly property int agents: Math.min(Work.agents.length, Math.max(rows - Math.min(4, Work.ready.length), 4))
        Item {
            width: 1
            height: 8 * root.k
        }
        readonly property var lines: Work.there ? [] : pad.text().split("\n").filter(l => l.trim())
        FileView {
            id: pad
            path: Work.there ? "" : Config.notesFile.replace(/^~/, Quickshell.env("HOME"))
            printErrors: false
        }
        Repeater {
            model: fold.lines.slice(0, fold.rows)
            Upright {
                required property string modelData
                height: fold.line
                DashText {
                    width: parent.width
                    height: parent.height
                    text: parent.modelData
                    textFormat: Text.PlainText
                }
            }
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
        // Three columns, or on a narrow screen two and the notes on a page of their own.
        readonly property bool three: width > 760 * root.k
        readonly property real column: three ? (width - 2 * between) * 0.25 : (width - between) * 0.36
        // The titles of what is ready are long: it has the most room.
        readonly property real middle: three ? (width - 2 * between) * 0.48 : width - between - column
        readonly property real line: Math.round(32 * root.k)
        readonly property real below: head.height + 8 * root.k
        readonly property real tall: height - below
        property string page: "tasks"
        function handleKey(event) {
            const down = event.key === Qt.Key_Down || event.key === Qt.Key_J, up = event.key === Qt.Key_Up || event.key === Qt.Key_K;
            if (down || up) {
                agents.step(down ? 1 : -1);
                ready.step(down ? 1 : -1);
            } else if (event.key === Qt.Key_E || event.key === Qt.Key_Return || event.key === Qt.Key_Enter) {
                page = "notes";
                notes.forceActiveFocus();
            } else if (event.key === Qt.Key_A)
                page = "tasks";
            else
                return false;
            return true;
        }
        DashHead {
            id: head
            name: Tr.t("dash.Work")
            pages: sheet.three ? [] : [["a", "tasks"], ["e", "notes"]]
            page: sheet.page
            onChosen: name => sheet.page = name
            about: Tr.t("work.about", {
                working: Work.working,
                ready: Work.ready.length
            })
        }
        Item {
            id: first
            y: sheet.below
            width: sheet.column
            height: sheet.tall
            visible: sheet.three || sheet.page === "tasks"
            Title {
                id: agentsTitle
                text: Work.agents.length > 0 ? Tr.t("work.agents") : Tr.t("work.noAgents")
                from: "herdr"
            }
            DashScroll {
                id: agents
                y: agentsTitle.height
                width: parent.width
                row: sheet.line
                height: row * Math.floor((parent.height - y - around.height) / row)
                Repeater {
                    model: Work.agents
                    DashAgent {
                        required property var modelData
                        agent: modelData
                    }
                }
            }
            // How many machines are there, and by name those that are not.
            Upright {
                id: around
                readonly property var lost: Work.machines.filter(m => m.state !== "connected").map(m => m.name)
                y: parent.height - height
                height: Work.machines.length > 0 ? Math.round(28 * root.k) : 0
                visible: height > 0
                DashText {
                    width: parent.width
                    height: parent.height
                    text: around.lost.length > 0 ? Tr.t("work.lost", {
                        names: around.lost.join(", ")
                    }) : Tr.t("work.machines", {
                        n: Work.machines.length
                    })
                    color: around.lost.length > 0 ? Colors.red : Colors.glassFaint
                }
            }
        }
        Item {
            x: sheet.column + sheet.between
            y: sheet.below
            visible: first.visible
            width: sheet.middle
            height: sheet.height - y
            Title {
                id: readyTitle
                text: Config.workRepos.length > 0 ? Tr.t("work.Ready") : Tr.t("work.noRepos")
                from: Config.workRepos.length > 0 ? "bd" : ""
            }
            DashScroll {
                id: ready
                y: readyTitle.height
                width: parent.width
                row: sheet.line
                height: row * Math.floor((parent.height - y) / row)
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
            x: sheet.three ? sheet.column + sheet.middle + 2 * sheet.between : 0
            y: sheet.below
            width: sheet.width - x
            height: sheet.tall
            visible: sheet.three || sheet.page === "notes"
            Title {
                id: notesTitle
                text: Tr.t("work.notes") + (ShellState.altHeld ? "  e" : "")
                from: Config.notesFile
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
        // Where it comes from.
        property alias from: source.text
        height: Math.round(28 * root.k)
        DashText {
            id: words
            width: Math.min(implicitWidth, parent.width)
            height: parent.height
            weight: Font.Bold
        }
        DashText {
            id: source
            x: words.width + 10
            width: Math.max(0, parent.width - x)
            height: parent.height
            elide: Text.ElideMiddle
            color: Colors.glassFaint
        }
    }
}
