.pragma library
// The settings files in TOML: read with the line of a mistake, and changed in place, so the comments and
// the order of a file written by hand stay. Pure functions, tested by tests/toml.mjs. Dates are not read: no setting is one.

function isTable(v) {
    return v !== null && typeof v === "object" && !Array.isArray(v);
}
function same(a, b) {
    if (Array.isArray(a) && Array.isArray(b))
        return a.length === b.length && a.every((v, i) => same(v, b[i]));
    if (isTable(a) && isTable(b))
        return Object.keys(a).length === Object.keys(b).length && Object.keys(a).every(k => has(b, k) && same(a[k], b[k]));
    return a === b;
}
function has(table, key) {
    return Object.prototype.hasOwnProperty.call(table, key);
}

// { data, items }. An item is a `key = value` or a [header]: its path, its lines in the text (start, end)
// and where its value is (from, to). `under`: the number of the header a value stands below, -1 for none.
function read(text) {
    let i = 0;
    const data = {}, items = [], opened = {}, closed = [];
    let here = data, at = [], under = -1;

    function fail(what) {
        throw new Error(`line ${text.slice(0, i).split("\n").length}: ${what}`);
    }
    function match(regex) {
        regex.lastIndex = i;
        const m = regex.exec(text);
        if (m)
            i = regex.lastIndex;
        return m ? m[0] : null;
    }
    const space = () => match(/[ \t]*/y);
    const blank = () => match(/(?:[ \t\r\n]|#[^\n]*)*/y);
    function lineEnd() {
        space();
        match(/#[^\n]*/y);
        if (i < text.length && match(/\r?\n/y) === null)
            fail(`"${text.slice(i).split("\n")[0].trim()}" does not belong here`);
    }
    function escapes(raw) {
        return raw.replace(/\\(?:u([0-9a-fA-F]{4})|U([0-9a-fA-F]{8})|([^]))/g, (all, u, U, c) => {
            const code = parseInt(u || U, 16);
            if (code <= 0x10ffff)
                return String.fromCodePoint(code);
            const known = {
                b: "\b",
                t: "\t",
                n: "\n",
                f: "\f",
                r: "\r",
                e: "\x1b",
                "\"": "\"",
                "\\": "\\"
            };
            return c && has(known, c) ? known[c] : fail(`\\${c || "U"} is not an escape; write \\\\ for a backslash, or use '...'`);
        });
    }
    function string() {
        let m = match(/"""(?:[^\\]|\\[^])*?"""(?:"{1,2}(?!"))?/y);
        if (m !== null)
            return escapes(m.slice(3, -3).replace(/^\r?\n/, "").replace(/((?:^|[^\\])(?:\\\\)*)\\[ \t]*\r?\n\s*/g, "$1"));
        m = match(/'''[^]*?'''(?:'{1,2}(?!'))?/y);
        if (m !== null)
            return m.slice(3, -3).replace(/^\r?\n/, "");
        m = match(/"(?:[^"\\\n]|\\[^\n])*"/y);
        if (m !== null)
            return escapes(m.slice(1, -1));
        m = match(/'[^'\n]*'/y);
        return m !== null ? m.slice(1, -1) : fail("a text without its closing quote");
    }
    function key() {
        const path = [];
        do {
            space();
            const word = text[i] === "\"" || text[i] === "'" ? string() : match(/[A-Za-z0-9_-]+/y);
            if (word === null)
                fail("a name is missing here");
            if (word === "__proto__")
                fail("this name is not allowed");
            path.push(word);
            space();
        } while (match(/\./y) !== null);
        return path;
    }
    function put(table, path, value) {
        for (const word of path.slice(0, -1)) {
            if (!has(table, word))
                table[word] = {};
            table = table[word];
            if (!isTable(table) || closed.includes(table))
                fail(`${word} has a value already`);
        }
        const last = path[path.length - 1];
        if (has(table, last))
            fail(`${path.join(".")} is set twice`);
        table[last] = value;
    }
    function value() {
        const c = text[i];
        if (c === "\"" || c === "'")
            return string();
        if (c === "[") {
            const list = [];
            i++;
            for (blank(); match(/\]/y) === null; blank()) {
                if (i >= text.length)
                    fail("a list without its closing ]");
                list.push(value());
                blank();
                if (match(/,/y) === null && text[i] !== "]")
                    fail("a comma or ] is missing in this list");
            }
            return list;
        }
        if (c === "{") {
            const table = {};
            i++;
            for (blank(); match(/\}/y) === null; blank()) {
                const path = key();
                if (match(/=/y) === null)
                    fail(`= is missing after ${path.join(".")}`);
                blank();
                put(table, path, value());
                blank();
                if (match(/,/y) === null && text[i] !== "}")
                    fail("a comma or } is missing here");
            }
            closed.push(table);
            return table;
        }
        const word = match(/[^\s,\]}#=]+/y);
        if (word === "true" || word === "false")
            return word === "true";
        if (word !== null && /^[+-]?(0|[1-9](_?\d)*)(\.\d(_?\d)*)?([eE][+-]?\d(_?\d)*)?$/.test(word) || /^0(x[0-9a-fA-F](_?[0-9a-fA-F])*|o[0-7](_?[0-7])*|b[01](_?[01])*)$/.test(word))
            return Number(word.replace(/_/g, ""));
        return fail(word === null ? "a value is missing here" : `${word} is not a value; a text needs quotes: "${word}"`);
    }

    for (blank(); i < text.length; blank()) {
        const start = text.lastIndexOf("\n", i - 1) + 1;
        if (match(/\[\[/y) !== null) {
            at = key();
            if (match(/\]\]/y) === null)
                fail("]] is missing");
            const name = JSON.stringify(at);
            if (!has(opened, name)) {
                put(data, at, []);
                opened[name] = "list";
            } else if (opened[name] !== "list")
                fail(`[${at.join(".")}] is there twice`);
            here = {};
            at.reduce((table, word) => table[word], data).push(here);
            lineEnd();
            under = items.push({
                path: at,
                header: true,
                list: true,
                start,
                end: i
            }) - 1;
        } else if (match(/\[/y) !== null) {
            at = key();
            if (match(/\]/y) === null)
                fail("] is missing");
            const name = JSON.stringify(at);
            if (has(opened, name))
                fail(`[${at.join(".")}] is there twice`);
            opened[name] = "table";
            here = data;
            for (const word of at) {
                if (!has(here, word))
                    here[word] = {};
                here = here[word];
                if (!isTable(here) || closed.includes(here))
                    fail(`${word} has a value already`);
            }
            lineEnd();
            under = items.push({
                path: at,
                header: true,
                start,
                end: i
            }) - 1;
        } else {
            const path = key();
            if (match(/=/y) === null)
                fail(`= is missing after ${path.join(".")}`);
            space();
            const from = i, got = value(), to = i;
            put(here, path, got);
            lineEnd();
            items.push({
                path: at.concat(path),
                start,
                end: i,
                from,
                to,
                under
            });
        }
    }
    return {
        data,
        items
    };
}

// The headings a file may group its settings under: [appearance], [bar], ...
function sections(schema) {
    return schema.map(s => s.section).filter((s, i, all) => s && all.indexOf(s) === i);
}
// The settings by name, wherever they stand: at the top or under a heading. `[bar]` is a heading and also a
// setting of its own (left, center, right): what is not the name of a setting stays with it.
function settings(schema, data) {
    const names = schema.map(s => s.key), heads = sections(schema), out = {};
    for (const key in data) {
        if (!heads.includes(key) || !isTable(data[key])) {
            out[key] = data[key];
            continue;
        }
        const rest = {};
        for (const name in data[key])
            (names.includes(name) ? out : rest)[name] = data[key][name];
        if (Object.keys(rest).length)
            out[key] = rest;
    }
    return out;
}
// The text with the names that settings had in older versions (`old` in the schema) as they are now.
function renewed(schema, text) {
    const heads = sections(schema);
    for (const spec of schema.filter(s => s.old))
        for (const old of spec.old.filter(o => text.includes(o)))
            for (;;) {
                const spot = read(text).items.find(e => !e.header && e.path[e.path.length - 1] === old && (e.path.length === 1 || e.path.length === 2 && heads.includes(e.path[0])));
                if (!spot)
                    break;
                const line = has(parse(schema, text), spec.key) ? "" : text.slice(spot.start, spot.from).replace(old, spec.key) + text.slice(spot.from, spot.end);
                text = text.slice(0, spot.start) + line + text.slice(spot.end);
            }
    return text;
}
function parse(schema, text) {
    return settings(schema, read(text).data);
}

function word(key) {
    return /^[A-Za-z0-9_-]+$/.test(key) ? key : show(key);
}
// A value on one line, but a long list on one line for each entry.
function show(v, wide = 0) {
    if (typeof v === "string")
        return JSON.stringify(v).replace(/\x7f/g, "\\u007f");
    if (Array.isArray(v)) {
        const all = v.map(e => show(e));
        const line = `[${all.join(", ")}]`;
        return wide && line.length > wide ? `[\n${all.map(e => `    ${e},\n`).join("")}]` : line;
    }
    if (isTable(v)) {
        const all = Object.keys(v).filter(k => v[k] !== null && v[k] !== undefined).map(k => `${word(k)} = ${show(v[k])}`);
        return all.length ? `{ ${all.join(", ")} }` : "{}";
    }
    return String(v);
}

function starts(path, head) {
    return head.every((w, i) => path[i] === w);
}
function drop(text, path) {
    const gone = read(text).items.filter(e => starts(e.path, path)).reverse();
    for (const e of gone)
        text = text.slice(0, e.start) + text.slice(e.end);
    return text;
}
function append(text, block) {
    return text.replace(/\s*$/, text.trim() ? "\n\n" : "") + block;
}
function add(text, path, value) {
    const { items } = read(text);
    if (isTable(value) && Object.keys(value).length) {
        if (items.some(e => e.header && !e.list && same(e.path, path)))
            return Object.keys(value).reduce((t, k) => add(t, path.concat(k), value[k]), text);
        if (path.length === 1)
            return append(text, `[${word(path[0])}]\n` + Object.keys(value).map(k => `${word(k)} = ${show(value[k], 90)}\n`).join(""));
    }
    if (path.length === 1 && Array.isArray(value) && value.length && value.every(v => isTable(v) && Object.keys(v).length))
        return append(text, value.map(v => `[[${word(path[0])}]]\n` + Object.keys(v).map(k => `${word(k)} = ${show(v[k], 90)}\n`).join("")).join("\n"));
    const line = `${word(path[path.length - 1])} = ${show(value, 90)}\n`;
    const head = path.slice(0, -1), under = head.length ? items.findIndex(e => e.header && same(e.path, head)) : -1;
    if (head.length && under < 0)
        return append(text, `[${head.map(word).join(".")}]\n${line}`);
    const mates = items.filter(e => !e.header && e.under === under);
    // After the last one there; else below the heading, or below the words the file begins with.
    const place = mates.length ? mates[mates.length - 1].end : under >= 0 ? items[under].end : /^(#[^\n]*(\n|$))*/.exec(text)[0].length;
    const before = text.slice(0, place), after = text.slice(place);
    const loose = !mates.length && under < 0;
    return before + (before && !before.endsWith("\n") ? "\n" : "") + (loose && before ? "\n" : "") + line + (loose && after && !after.startsWith("\n") ? "\n" : "") + after;
}
// `heading`: other settings stand below this name too, so it is never taken out as a whole.
function change(text, path, old, value, heading = false) {
    const spot = read(text).items.find(e => !e.header && same(e.path, path));
    if (spot)
        return text.slice(0, spot.from) + show(value, 90) + text.slice(spot.to);
    if (!isTable(old) || !isTable(value) || !Object.keys(value).length && !heading)
        return add(drop(text, path), path, value);
    for (const key of Object.keys(old).concat(Object.keys(value).filter(k => !has(old, k)))) {
        const next = path.concat(key);
        if (!has(value, key))
            text = drop(text, next);
        else if (!has(old, key))
            text = add(text, next, value[key]);
        else if (!same(old[key], value[key]))
            text = change(text, next, old[key], value[key]);
    }
    return text;
}

// `var`: a const is not seen from the files that import this.
var opening = `# Lattice settings. Save this file and the running shell takes it at once.
# Every setting, with its values: docs/config.md. A setting that is not here keeps its default.
# The settings panel (super alt v) writes here too; it leaves your comments and your order alone.
`;

// The text with the settings of `want` in it, and no others. Only what differs is touched.
function write(schema, text, want) {
    const heads = sections(schema), section = key => (schema.find(s => s.key === key) || {}).section;
    // Single values first, then what gets a heading of its own.
    const block = key => section(key) ? 1 : isTable(want[key]) || Array.isArray(want[key]) ? 2 : 0;
    // In the order of the schema; what it does not know goes last. Qt's sort does not keep equals in order.
    const names = schema.map(s => s.key).concat(Object.keys(want));
    const order = Object.keys(want).sort((a, b) => block(a) - block(b) || names.indexOf(a) - names.indexOf(b));
    const clean = JSON.parse(JSON.stringify(want));
    // An empty heading says nothing.
    for (const head of heads)
        if (isTable(clean[head]) && !Object.keys(clean[head]).length)
            delete clean[head];
    try {
        let out = text;
        const now = parse(schema, text);
        for (const key in now) {
            if (has(clean, key) && same(now[key], clean[key]))
                continue;
            const raw = read(out).data;
            for (const path of [[key]].concat(heads.filter(h => isTable(raw[h]) && has(raw[h], key)).map(h => [h, key]))) {
                if (path.length === 1 && !has(raw, key))
                    continue;
                // `[bar]` as a heading: only its own parts go, not the settings below it.
                if (path.length === 1 && heads.includes(key))
                    out = change(out, path, now[key], clean[key] || {}, true);
                else
                    out = has(clean, key) ? change(out, path, now[key], clean[key]) : drop(out, path);
            }
        }
        for (const key of order)
            if (has(clean, key) && !has(now, key))
                out = add(out, section(key) ? [section(key), key] : [key], clean[key]);
        if (same(parse(schema, out), clean))
            return out;
    } catch (e) {}
    // A file laid out in a way the steps above can not follow: written anew.
    return order.filter(key => has(clean, key)).reduce((t, key) => add(t, section(key) ? [section(key), key] : [key], clean[key]), opening);
}
