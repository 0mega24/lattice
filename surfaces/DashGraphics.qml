pragma ComponentBehavior: Bound
import QtQuick
import qs.config
import qs.theme
import qs.services
import qs.components

// Each graphics card with the programs that use it, then Shale, which draws on them.
DashScroll {
    id: root
    readonly property real k: Config.textScale
    readonly property var cards: SystemStats.hw.gpus
    readonly property var shale: SystemStats.shale
    readonly property var effects: SystemStats.effects
    readonly property var windows: Object.values(Shale.windows)
    spacing: 2

    // A name, and facts beside it.
    component Title: Upright {
        property string name
        property string about
        property string now
        height: Math.round(30 * root.k)
        DashText {
            id: own
            width: Math.min(implicitWidth, parent.width * 0.6)
            height: parent.height
            text: parent.name
            weight: Font.Bold
        }
        DashText {
            x: own.width + 12
            width: right_.x - x - 12
            height: parent.height
            text: parent.about
            color: Colors.glassFaint
        }
        DashText {
            id: right_
            x: parent.width - width
            height: parent.height
            text: parent.now
            color: Colors.glassDim
        }
    }
    // Up to four facts in a line: [[value, what it is, tone], ...]
    component Facts: Upright {
        id: facts
        property var list: []
        height: Math.round(24 * root.k)
        Repeater {
            id: all
            model: facts.list.length
            Row {
                id: fact
                required property int index
                readonly property var info: facts.list[index] ?? ["", ""]
                // In quarters, as the line above, or after a longer one.
                readonly property Item before: index > 0 ? all.itemAt(index - 1) : null
                x: Math.max(index * facts.width / 4, before ? before.x + before.width + 14 * root.k : 0)
                height: facts.height
                spacing: 7
                DashText {
                    height: parent.height
                    text: fact.info[0]
                    weight: Font.Bold
                    color: fact.info[2] ?? Colors.glassInk
                }
                DashText {
                    height: parent.height
                    text: fact.info[1]
                    color: Colors.glassFaint
                }
            }
        }
    }

    Repeater {
        model: root.cards.length
        Column {
            id: card
            required property int index
            readonly property var info: root.cards[index] ?? {
                key: "",
                name: "",
                role: ""
            }
            readonly property var now: SystemStats.gpus[info.key] ?? {
                load: 0,
                video: 0,
                temp: 0,
                memTotal: 0,
                freq: 0,
                asleep: false
            }
            readonly property var clients: now.clients ?? []
            width: root.width
            bottomPadding: 10 * root.k
            function percent(v) {
                return v.toFixed(v < 10 ? 1 : 0) + " %";
            }
            Title {
                name: card.info.name
                about: card.info.role ? Tr.t("role." + card.info.role) : ""
                now: card.now.asleep ? Tr.t("state.asleep") : card.now.freq > 0 ? Tr.t("size.mhzOf", {
                    used: card.now.freq,
                    total: card.now.maxFreq
                }) : Tr.t("state.idle")
            }
            Facts {
                list: [[card.percent(card.now.load), Tr.t("graphics.busy")], [card.percent(card.now.video), Tr.t("graphics.video")]].concat(card.now.temp > 0 ? [[Math.round(card.now.temp) + "°", Tr.t("graphics.heat"), SystemStats.heatTone(card.now.temp, Colors.glassInk)]] : []).concat(card.now.memTotal > 0 ? [[card.now.memUsed.toFixed(1), Tr.t("size.ofGb", {
                            total: Math.round(card.now.memTotal)
                        })]] : [])
            }
            Repeater {
                // By number, so the rows stay and only their bars move.
                model: Math.min(root.cards.length > 1 ? 3 : 4, card.clients.length)
                Item {
                    id: client
                    required property int index
                    readonly property var info: card.clients[index] ?? {
                        name: "",
                        pct: 0
                    }
                    width: root.width
                    height: Math.round(26 * root.k)
                    Upright {
                        height: parent.height
                        DashText {
                            width: parent.width * 0.25 - 8
                            height: parent.height
                            text: client.info.name
                            color: Colors.glassDim
                        }
                        DashText {
                            x: parent.width - width
                            height: parent.height
                            text: client.info.pct.toFixed(1) + " %"
                        }
                    }
                    DashBar {
                        x: parent.width * 0.25
                        y: (parent.height - height) / 2
                        width: parent.width - x - 72 * root.k
                        height: Math.round(10 * root.k)
                        value: client.info.pct / Math.max(1, card.clients[0]?.pct ?? 1)
                    }
                }
            }
        }
    }
    Title {
        name: "Shale"
        about: Tr.t("graphics.shale")
        now: root.effects?.renderer ?? Tr.t("graphics.silent")
    }
    Facts {
        list: [[(root.shale?.fps ?? 0).toFixed(1), Tr.t("graphics.fps")], [(root.shale?.commitAvg ?? 0).toFixed(2), Tr.t("graphics.mean")], [(root.shale?.commitMax ?? 0).toFixed(1), Tr.t("graphics.longest")], [root.shale?.blurNodes ?? 0, Tr.t("graphics.blurred")]]
    }
    Facts {
        list: [[Tr.t("count.of", {
                    n: root.windows.filter(w => w.visible).length,
                    all: root.windows.length
                }), Tr.t("graphics.windows")], [root.effects?.blur.enabled ? root.effects.blur.strength : Tr.t("state.off"), Tr.t("graphics.blur")], [root.effects?.corner.configured_radius ?? 0, Tr.t("graphics.corners")], [root.effects?.animation.enabled ? Tr.t("state.on") : Tr.t("state.off"), Tr.t("graphics.motion")]]
    }
    Item {
        width: root.width
        height: Math.round(44 * root.k)
        Sparkline {
            y: 6
            width: parent.width
            height: parent.height - y
            color: Colors.glassBright
            even: true
            capacity: SystemStats.points
            values: SystemStats.fpsHistory
            max: 60
        }
    }
}
