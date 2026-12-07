import QtQuick

// An Entry whose value cycles through options: a click or its key for the next, h / l both ways.
Entry {
    property var options: []
    property int index: 0
    icon: "settings"
    value: options[index] ?? ""
    onActivated: adjusted(1)
    onAdjusted: d => index = (index + d + options.length) % options.length
}
