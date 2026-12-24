import QtQuick
import Quickshell.Io
import "words.js" as Words

// The words of the shell in one language. A key that the language does not have is English. A file in the config folder
// (lang/de.json) goes over the one that comes with the shell, so it can add a language or change single words. Live.
QtObject {
    id: root
    // The code of the language, or "auto" for that of the session.
    property string language: "auto"
    // Plain paths, without a slash at the end: the folder of the shell and the config folder.
    property string shipped
    property string own
    readonly property var codes: Words.codes(language, Qt.locale().name)
    readonly property var locale: Qt.locale(codes[0])
    readonly property var tables: [ownExact.words, exact.words, ownShort.words, short_.words, english.words]

    function t(key, args) {
        return Words.say(tables, key, args);
    }
    function has(key) {
        return tables.some(table => table[key] !== undefined);
    }
    // What a helper said: its English sentence is the key.
    function said(sentence) {
        const key = "said." + sentence.trim();
        return has(key) ? t(key) : sentence;
    }
    // A date in the names of the language; `format` as in Qt.formatDate.
    function date(when, format) {
        return when.toLocaleString(locale, format);
    }

    component Table: FileView {
        property var words: ({})
        blockLoading: true
        printErrors: false
        watchChanges: true
        onFileChanged: reload()
        onLoadFailed: words = {}
        onLoaded: {
            try {
                words = JSON.parse(text());
            } catch (e) {
                console.warn("lang:", path, "unreadable:", e);
            }
        }
    }
    property Table ownExact: Table {
        path: `${root.own}/lang/${root.codes[0]}.json`
    }
    property Table exact: Table {
        path: `${root.shipped}/lang/${root.codes[0]}.json`
    }
    property Table ownShort: Table {
        path: `${root.own}/lang/${root.codes[root.codes.length - 1]}.json`
    }
    property Table short_: Table {
        path: `${root.shipped}/lang/${root.codes[root.codes.length - 1]}.json`
    }
    property Table english: Table {
        path: `${root.shipped}/lang/en.json`
    }
}
