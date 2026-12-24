pragma ComponentBehavior: Bound
import QtQuick
import Quickshell.Io
import Quickshell.Services.UPower
import qs.config
import qs.theme
import qs.services
import qs.components

// How full the battery was in the last hours, what is drawn from it, how worn it is, and the power profiles where there are any.
Column {
    id: root
    property var panel
    spacing: 2
    readonly property var battery: Switches.battery
    // The display device is a sum: only the battery itself says how worn it is.
    readonly property var cell: UPower.devices.values.find(d => d.isLaptopBattery && d.healthSupported) ?? battery
    readonly property int cycles: Number(count.text()) || 0
    FileView {
        id: count
        path: root.cell.nativePath ? `/sys/class/power_supply/${root.cell.nativePath}/cycle_count` : ""
        printErrors: false
    }
    readonly property var log: Store.batteryLog
    readonly property real span: Math.max(3600000, Date.now() - (log[0]?.[0] ?? Date.now()))
    Item {
        width: root.width
        height: visible ? 150 : 0
        visible: root.log.length > 2
        Canvas {
            id: line
            x: 14
            width: parent.width - 28
            height: 112
            renderStrategy: Canvas.Cooperative
            readonly property color stroke: Colors.glassBright
            onStrokeChanged: requestPaint()
            onWidthChanged: requestPaint()
            onPaint: {
                const c = getContext("2d");
                c.reset();
                const now = Date.now(), at = p => [width * (1 - (now - p[0]) / root.span), 2 + (height - 4) * (1 - p[1] / 100)];
                const points = root.log.concat([[now, Switches.charge * 100]]).map(at);
                c.beginPath();
                points.forEach((p, i) => i ? c.lineTo(p[0], p[1]) : c.moveTo(p[0], p[1]));
                c.strokeStyle = stroke;
                c.lineWidth = 2;
                c.lineJoin = "round";
                c.stroke();
                c.lineTo(width, height);
                c.lineTo(points[0][0], height);
                c.closePath();
                c.fillStyle = Colors.alpha(stroke, 0.16);
                c.fill();
            }
        }
        Repeater {
            model: 3
            Label {
                required property int index
                x: 14 + index * (line.width - width) / 2
                y: 118
                text: index === 2 ? Tr.t("time.now") : Qt.formatTime(new Date(Date.now() - root.span * (1 - index / 2)), "HH:mm")
                font.pixelSize: root.panel.letters
                color: Colors.glassFaint
            }
        }
    }
    RibbonRow {
        panel: root.panel
        told: true
        visible: Math.abs(root.battery.changeRate) > 0.05
        icon: "activity"
        words: Math.abs(root.battery.changeRate).toFixed(1) + " W"
        about: Switches.charging ? Tr.t("battery.in") : Tr.t("battery.out")
    }
    RibbonRow {
        panel: root.panel
        told: true
        visible: root.cell.healthSupported
        icon: "battery"
        words: Math.round(root.cell.healthPercentage) + " %"
        about: Tr.t("battery.health")
    }
    RibbonRow {
        panel: root.panel
        told: true
        visible: root.cycles > 0
        icon: "rotate"
        words: root.cycles
        about: Tr.t("battery.cycles")
    }
    Repeater {
        model: !Extras.hasPowerProfiles ? [] : [[PowerProfile.PowerSaver, Tr.t("profile.Saver")], [PowerProfile.Balanced, Tr.t("profile.Balanced")]].concat(PowerProfiles.hasPerformanceProfile ? [[PowerProfile.Performance, Tr.t("profile.Performance")]] : [])
        RibbonRow {
            required property var modelData
            required property int index
            panel: root.panel
            key: String(index + 1)
            live: PowerProfiles.profile === modelData[0]
            icon: ["moon", "activity", "sun"][index]
            words: modelData[1]
            onUsed: PowerProfiles.profile = modelData[0]
        }
    }
}
