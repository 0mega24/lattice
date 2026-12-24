import QtQuick
import QtQuick.Layouts
import qs.config
import qs.theme
import qs.services

// The day in full, and the weather when a place is set.
ColumnLayout {
    readonly property bool ready: true
    spacing: 2
    Words {
        text: Tr.date(Clock.date, Tr.t("date.long"))
        bold: true
        font.pixelSize: 24 * Config.textScale
    }
    Words {
        // Once is enough: the bar, the island or a widget may show it already.
        visible: Weather.ready && !Config.islandSide.includes("weather") && !Config.widgets.some(w => w.item === "weather") && !Object.values(Config.bar).some(l => l.includes?.("weather"))
        text: Math.round(Weather.temperature) + "°, " + Weather.summary
        font.pixelSize: 17 * Config.textScale
        color: Colors.wallDim
    }
}
