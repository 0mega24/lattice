// A row whose value goes through its options: a press or its key takes the next one.

RibbonRow {
    property var options: []
    property int index: 0
    about: options[index] ?? ""
    onUsed: index = (index + 1) % options.length
}
