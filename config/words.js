.pragma library
// Finds the words of a key (lang/en.json has all of them). `tables` are the files of a language, the one that counts first.
// {name} in a text is filled from `args`. A text with forms ({"one": "{n} window", "other": "{n} windows"}) is picked by args.n.
// shortcut: only one and other, as in English and German; a language with more forms (Polish) needs a rule here.

function fill(text, args) {
    return text.replace(/\{(\w+)\}/g, (all, name) => args && args[name] !== undefined ? String(args[name]) : all);
}

function say(tables, key, args) {
    for (const table of tables) {
        const found = table[key];
        const text = found && typeof found === "object" ? found[args && args.n === 1 ? "one" : "other"] : found;
        if (typeof text === "string")
            return fill(text, args);
    }
    return key;
}

// The files to look for, the most exact first: de_AT, de. English is always there below them.
function codes(language, system) {
    const name = (!language || language === "auto" ? system : language).replace("-", "_");
    return [...new Set([name, name.split("_")[0]])];
}
