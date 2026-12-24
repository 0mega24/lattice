pragma ComponentBehavior: Bound
import QtQuick
import qs.config
import qs.theme
import qs.services
import qs.components

// What works, over the last 80 seconds: what Config.dashboardLoads has of the processor, the memory, the graphics
// cards with their own, and the battery as a level.
DashScroll {
    id: root
    readonly property real k: Config.textScale
    readonly property var parts: {
        const all = SystemStats.loads.map((l, i) => {
            const g = SystemStats.gpus[l.key], own = g?.memTotal > 0 ? Tr.t("size.gbOf", {
                used: g.memUsed.toFixed(1),
                total: Math.round(g.memTotal)
            }) : "";
            return {
                name: i === 0 ? Tr.t("dash.processor") : SystemStats.loads.length > 2 ? l.name : Tr.t("dash.graphics"),
                value: l.asleep ? Tr.t("state.asleep") : Math.round(l.load) + " %",
                about: [i === 0 || SystemStats.loads.length < 3 ? l.name : "", own].filter(w => w).join(", "),
                temp: l.temp,
                line: SystemStats.history[l.key] ?? []
            };
        });
        const memory = {
            name: Tr.t("dash.memory"),
            value: Tr.t("size.gbOf", {
                used: SystemStats.memUsed.toFixed(1),
                total: Math.round(SystemStats.memTotal)
            }),
            about: "",
            temp: 0,
            line: SystemStats.history.ram ?? []
        };
        const battery = Switches.hasBattery ? [
            {
                name: Tr.t("dash.battery"),
                value: Switches.percent + " %",
                about: Switches.lasts,
                temp: 0,
                level: Switches.charge
            }
        ] : [];
        const own = {
            processor: [all[0]],
            memory: [memory],
            graphics: all.slice(1),
            battery
        };
        return Config.dashboardLoads.reduce((a, n) => a.concat(own[n] ?? []), []);
    }
    readonly property real each: Math.max(66 * k, Math.min(96 * k, height / Math.max(1, parts.length)))
    Repeater {
        // By number: the readings are a new list each time, the rows stay.
        model: root.parts.length
        Item {
            id: row
            required property int index
            readonly property var info: root.parts[index] ?? {}
            width: root.width
            height: root.each
            Upright {
                height: Math.round(28 * root.k)
                DashText {
                    id: name
                    height: parent.height
                    width: Math.min(implicitWidth, parent.width * 0.4)
                    text: row.info.name ?? ""
                }
                DashText {
                    id: value
                    x: name.width + 12
                    height: parent.height
                    text: row.info.value ?? ""
                    weight: Font.Bold
                }
                DashText {
                    x: value.x + value.width + 12
                    width: temp.x - x - 12
                    height: parent.height
                    text: row.info.about ?? ""
                    color: Colors.glassFaint
                }
                DashText {
                    id: temp
                    x: parent.width - width
                    height: parent.height
                    text: row.info.temp > 0 ? Math.round(row.info.temp) + "°" : ""
                    color: SystemStats.heatTone(row.info.temp ?? 0, Colors.glassDim)
                }
            }
            Sparkline {
                y: Math.round(30 * root.k)
                width: parent.width
                height: parent.height - y - 8 * root.k
                visible: row.info.level === undefined
                color: Colors.glassBright
                even: true
                capacity: SystemStats.points
                values: visible ? row.info.line ?? [] : []
            }
            DashBar {
                y: Math.round(34 * root.k)
                height: Math.round(14 * root.k)
                visible: row.info.level !== undefined
                value: row.info.level ?? 0
                tone: value * 100 < Config.batteryLow ? Colors.mix(Colors.raised, Colors.red, 0.65) : Colors.glassChosen
            }
        }
    }
}
