import QtQuick

// Words of the capture tool, plain on the dimmed screen. With a `key` they are something to do, and the letter of the
// key is lit in them, or stands after them when a language has a word without it.
Text {
    id: root
    property var theme: null
    property string use: "words"
    property string words: ""
    property string key: ""
    property color accent: theme?.accent ?? "white"
    readonly property var face: theme?.faces[use] ?? null
    readonly property int at: {
        if (key.length !== 1)
            return -1;
        const low = words.toLowerCase(), all = low.split(" ");
        const n = all.findIndex(w => w.startsWith(key));
        return n < 0 ? low.indexOf(key) : all.slice(0, n).join(" ").length + (n ? 1 : 0);
    }
    function esc(s) {
        return s.replace(/&/g, "&amp;").replace(/</g, "&lt;");
    }
    readonly property string after: at < 0 && key.length === 1 && words ? key : ""
    textFormat: at < 0 && !after ? Text.PlainText : Text.StyledText
    text: after ? esc(words) + `&nbsp;&nbsp;<font color="${accent}">${after}</font>` : at < 0 ? words : esc(words.slice(0, at)) + `<font color="${accent}">${words[at]}</font>` + esc(words.slice(at + 1))
    color: theme?.ink ?? "white"
    font.family: face?.family ?? "sans"
    font.weight: face?.weight ?? Font.Normal
    font.variableAxes: face?.axes ?? ({})
    font.features: ({
            "tnum": 1
        })
}
