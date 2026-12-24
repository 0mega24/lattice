pragma Singleton
import QtQuick
import Quickshell

// The words of the shell: Tr.t("ribbon.power"), Tr.t("count.windows", {n: 3}). They are in lang/en.json.
Speech {
    language: Config.language
    shipped: Quickshell.shellDir
    own: Config.dir

    // A setting has its English in data/settings.json; a language gives settings.KEY.label, .help, .unit, .placeholder
    // and .choice.VALUE.
    function setting(s, part) {
        const key = `settings.${s.key}.${part}`;
        return has(key) ? t(key) : s[part];
    }
    function choice(s, value) {
        const key = `settings.${s.key}.choice.${value}`;
        return has(key) ? t(key) : String(s.choices.find(c => c[0] === value)?.[1] ?? value);
    }
}
