import QtQuick
import Quickshell

// Example plugin: a mode of the launcher. Typed after its sign, words are turned into capitals or around; enter copies them.
Item {
    // The first character that starts it, and its word in the line.
    readonly property string sign: "~"
    readonly property string label: "letters"
    // What is typed after the sign.
    property string words: ""
    readonly property var hits: words ? [["Capitals", words.toUpperCase()], ["Small letters", words.toLowerCase()], ["Backwards", [...words].reverse().join("")]].map(([about, text]) => ({
                name: text,
                more: about,
                mark: "clipboard",
                run: () => Quickshell.execDetached(["wl-copy", "--", text])
            })) : []
}
