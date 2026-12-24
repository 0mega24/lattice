pragma ComponentBehavior: Bound
import QtQuick
import qs.config
import qs.theme
import qs.services
import qs.components

// How full each volume is, as a piece cut at its value. Open: every volume of every drive, what the drives do now, and the network shares.
Item {
    id: root
    readonly property real k: Config.textScale
    function part(v) {
        return v.used / Math.max(0.001, v.total);
    }
    function tone(v) {
        const level = SystemStats.fullLevel(v);
        return level ? Colors.mix(Colors.raised, level > 1 ? Colors.red : Colors.yellow, 0.62) : Colors.glassChosen;
    }
    function nameOf(v) {
        return v.mount === "/" ? Tr.t("storage.system") : v.mount.replace(/^\/(run\/media\/[^/]+|mnt|media)\//, "").replace(/^\//, "");
    }

    readonly property Component folded: DashFold {
        id: fold
        readonly property var volumes: SystemStats.top(SystemStats.volumes, 5, v => root.part(v))
        name: SystemStats.fullest ? root.nameOf(SystemStats.fullest) : Tr.t("dash.storage")
        large: SystemStats.fullest ? Math.round(100 * root.part(SystemStats.fullest)) + " %" : "–"
        readonly property real each: Math.min(92 * root.k, (room - 8 * root.k) / Math.max(1, volumes.length))
        Item {
            width: 1
            height: 8 * root.k
        }
        Repeater {
            model: fold.volumes.length
            Item {
                id: volume
                required property int index
                readonly property var info: fold.volumes[index] ?? {
                    mount: "",
                    used: 0,
                    total: 1
                }
                width: fold.width
                height: fold.each
                DashPair {
                    id: words
                    name: root.nameOf(volume.info)
                    value: Math.round(100 * root.part(volume.info))
                }
                DashBar {
                    y: words.height + 2
                    height: Math.min(38 * root.k, fold.each - y - 10 * root.k)
                    value: root.part(volume.info)
                    tone: root.tone(volume.info)
                }
            }
        }
        DashPair {
            visible: fold.volumes.length < 4
            name: Tr.t("storage.free")
            value: SystemStats.size(SystemStats.free)
        }
    }

    readonly property Component opened: Item {
        id: sheet
        // The rate and the heat of the drives are read only while this shows.
        Component.onCompleted: SystemStats.detail = "drives"
        Component.onDestruction: if (SystemStats.detail === "drives")
            SystemStats.detail = ""
        function handleKey(event) {
            const down = event.key === Qt.Key_Down || event.key === Qt.Key_J, up = event.key === Qt.Key_Up || event.key === Qt.Key_K;
            if (down || up)
                list.step(down ? 1 : -1);
            return down || up;
        }
        readonly property var drives: SystemStats.hw.drives
        // Many drives stand in two columns where there is room, so none is out of sight.
        readonly property real between: 44 * root.k
        readonly property int columns: drives.length > 2 && width > 760 * root.k ? 2 : 1
        readonly property int each: Math.ceil(drives.length / columns)
        // The volumes and the drives of the longest column.
        readonly property int count: Math.max(1, ...Array.from({
            length: columns
        }, (_, c) => drives.slice(c * each, (c + 1) * each).reduce((a, d) => a + d.volumes.length, 0)))
        DashHead {
            id: head
            name: Tr.t("dash.Storage")
            about: Tr.t("storage.freeOn", {
                size: SystemStats.size(SystemStats.free),
                n: sheet.drives.length
            })
        }
        readonly property bool shares: SystemStats.hw.shares.length > 0
        readonly property real room: height - head.height - (shares ? 34 * root.k : 0)
        // The bars take what is left, up to a height.
        readonly property real thick: Math.max(14 * root.k, Math.min(44 * root.k, (room - each * 34 * root.k) / count - 40 * root.k))
        DashScroll {
            id: list
            y: head.height
            width: parent.width
            height: sheet.room
            Row {
                spacing: sheet.between
                Repeater {
                    model: sheet.columns
                    Column {
                        id: half
                        required property int index
                        width: (list.width - (sheet.columns - 1) * sheet.between) / sheet.columns
                        Repeater {
                            model: Math.min(sheet.each, sheet.drives.length - half.index * sheet.each)
                            Column {
                                id: drive
                                required property int index
                                readonly property var info: sheet.drives[half.index * sheet.each + index] ?? {
                                    key: "",
                                    name: "",
                                    bus: "",
                                    volumes: []
                                }
                                readonly property var traffic: SystemStats.traffic[info.key]
                                width: half.width
                                Upright {
                                    height: Math.round(34 * root.k)
                                    DashText {
                                        width: now.x - 12
                                        height: parent.height
                                        text: [drive.info.name, drive.info.bus, drive.info.key].filter(w => w).join(", ")
                                        color: Colors.glassFaint
                                    }
                                    DashText {
                                        id: now
                                        x: heat.x - width - (heat.text ? 14 : 0)
                                        height: parent.height
                                        text: (drive.traffic?.rate ?? 0) < 100000 ? Tr.t("state.idle") : (drive.traffic.rate / 1e6).toFixed(1) + " MB/s"
                                        color: Colors.glassDim
                                    }
                                    DashText {
                                        id: heat
                                        x: parent.width - width
                                        height: parent.height
                                        text: drive.traffic?.temp > 0 ? Math.round(drive.traffic.temp) + "°" : ""
                                        color: SystemStats.heatTone(drive.traffic?.temp ?? 0, Colors.glassDim)
                                    }
                                }
                                Repeater {
                                    model: drive.info.volumes.length
                                    Column {
                                        id: volume
                                        required property int index
                                        readonly property var info: drive.info.volumes[index] ?? {
                                            mount: "",
                                            fs: "",
                                            used: 0,
                                            total: 1
                                        }
                                        width: half.width
                                        bottomPadding: 10 * root.k
                                        Upright {
                                            height: Math.round(30 * root.k)
                                            DashText {
                                                id: name
                                                width: Math.min(implicitWidth, parent.width * 0.5)
                                                height: parent.height
                                                text: root.nameOf(volume.info)
                                                weight: Font.Bold
                                            }
                                            DashText {
                                                x: name.width + 12
                                                width: percent.x - x - 12
                                                height: parent.height
                                                text: Tr.t("storage.volume", {
                                                    used: SystemStats.size(volume.info.used),
                                                    total: SystemStats.size(volume.info.total),
                                                    fs: volume.info.fs
                                                })
                                                color: Colors.glassDim
                                            }
                                            DashText {
                                                id: percent
                                                x: parent.width - width
                                                height: parent.height
                                                text: Math.round(100 * root.part(volume.info)) + " %"
                                                weight: Font.Bold
                                                color: SystemStats.fullTone(volume.info, Colors.glassInk)
                                            }
                                        }
                                        DashBar {
                                            // A boot partition and the like stay low.
                                            height: volume.info.total > 3 ? sheet.thick : 14 * root.k
                                            value: root.part(volume.info)
                                            tone: root.tone(volume.info)
                                        }
                                    }
                                }
                            }
                        }
                    }
                }
            }
        }
        // Connected, or asleep until something uses them. Never opened from here.
        Upright {
            y: parent.height - height
            height: Math.round(30 * root.k)
            visible: sheet.shares
            clip: true
            Row {
                height: parent.height
                spacing: 22 * root.k
                DashText {
                    height: parent.height
                    text: Tr.t("storage.shares")
                    color: Colors.glassFaint
                }
                Repeater {
                    model: SystemStats.hw.shares
                    Row {
                        id: share
                        required property var modelData
                        height: parent?.height ?? 0
                        spacing: 10
                        Rectangle {
                            anchors.verticalCenter: parent.verticalCenter
                            width: 14
                            height: 14
                            radius: Theme.radiusChip
                            color: share.modelData.on ? Colors.accent : Colors.alpha(Colors.glassInk, 0.22)
                        }
                        DashText {
                            height: parent.height
                            text: share.modelData.name
                        }
                        DashText {
                            height: parent.height
                            visible: sheet.width > (90 + 170 * SystemStats.hw.shares.length) * root.k
                            text: share.modelData.on ? Tr.t("state.connected") : Tr.t("state.asleep")
                            color: Colors.glassFaint
                        }
                    }
                }
            }
        }
    }
}
