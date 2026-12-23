import QtQuick
import qs.config
import qs.theme

// The words of something a key triggers. With quiet key labels the key is lit inside the words
// when they have that letter (`has`), so it needs no label of its own beside them.
Label {
    id: root
    property string words: ""
    property string key: ""
    // Off for a row that shows a value: its key goes to the end of the row.
    property bool light: true
    property color litColor: Colors.accent
    readonly property int at: {
        if (!light || key.length !== 1 || !/[a-z]/i.test(key) || Config.keyLabels !== "quiet")
            return -1;
        const text = words.toLowerCase(), k = key.toLowerCase();
        const start = text.split(" ").findIndex(w => w.startsWith(k));
        return start < 0 ? text.indexOf(k) : text.split(" ").slice(0, start).join(" ").length + (start ? 1 : 0);
    }
    // A disabled row keeps its place but does not light a key that would do nothing.
    readonly property bool has: at >= 0
    property bool fired: false

    function flash() {
        fired = true;
        unlit.restart();
    }
    function esc(s) {
        return s.replace(/&/g, "&amp;").replace(/</g, "&lt;");
    }
    function lit(s) {
        // The line keeps the letter findable where the accent is close to the ink.
        return `<b><u><font color="${litColor}">${s}</font></u></b>`;
    }
    textFormat: has ? Text.StyledText : Text.PlainText
    text: !has || !enabled ? words : fired ? lit(esc(words)) : esc(words.slice(0, at)) + lit(words[at]) + esc(words.slice(at + 1))
    Timer {
        id: unlit
        interval: Motion.fast1 + 60
        onTriggered: root.fired = false
    }
}
