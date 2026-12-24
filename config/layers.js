.pragma library
// Setting values in layers: the defaults of data/settings.json, then defaults.toml (home-manager
// or by hand), then config.toml (what the shell saves), then fixed.toml (home-manager: final). Pure functions, tested by tests/config.mjs.

function isObject(v) {
    return v !== null && typeof v === "object" && !Array.isArray(v);
}

// Whether `value` fits the setting. A value that does not is skipped, so the layer below shows.
function valid(spec, value) {
    switch (spec.type) {
    case "bool":
        return typeof value === "boolean";
    case "number":
        return typeof value === "number" && isFinite(value) && !(value < spec.min) && !(value > spec.max);
    case "choice":
        return spec.choices.some(c => c[0] === value);
    case "text":
    case "path":
        return typeof value === "string";
    case "object":
        return isObject(value);
    case "list":
        return Array.isArray(value) && !(value.length < spec.min) && (!spec.choices || value.every(v => spec.choices.some(c => c[0] === v) || (spec.plugins && /^plugin:./.test(v)) || (spec.was && v in spec.was)));
    }
    return false;
}

// Names a list had in an older version (`was` in the schema: {old: [new, ...]}) become what they are now.
function renamed(spec, value) {
    return spec.was ? value.reduce((all, v) => all.concat(spec.was[v] ?? [v]), []).filter((v, i, all) => all.indexOf(v) === i) : value;
}

// "~/x" in a path setting is the home folder.
function expand(spec, value, home) {
    return spec.type === "path" && value.startsWith("~/") ? home + value.slice(1) : value;
}

// What a setting nobody set is while the one it `follows` has `value`: its own default at that one's default,
// and with it down to 0 and up to 1. Both defaults lie between 0 and 1.
function followed(spec, lead, value) {
    return Math.round(Math.pow(value, Math.log(spec.default) / Math.log(lead.default)) * 100) / 100;
}

// The values of every setting: the schema default, then each source in order. An object keeps the
// default of each key a source leaves out.
function layer(schema, home, ...sources) {
    const out = {};
    for (const spec of schema) {
        let value = spec.default;
        for (const source of sources)
            if (source && valid(spec, source[spec.key]))
                value = spec.type === "object" ? Object.assign({}, spec.default, source[spec.key]) : source[spec.key];
        out[spec.key] = renamed(spec, expand(spec, value, home));
    }
    for (const spec of schema.filter(s => s.follows && !sources.some(from => from && valid(s, from[s.key]))))
        out[spec.key] = followed(spec, schema.find(s => s.key === spec.follows), out[spec.follows]);
    return out;
}

// What config.toml is saved against, and what a reset gives: the values without config.toml, but what follows
// another setting follows the one in use (`values`).
function standard(schema, home, defaults, values) {
    const out = layer(schema, home, defaults);
    const followers = schema.filter(s => s.follows), leads = {};
    for (const spec of followers)
        leads[spec.follows] = values[spec.follows];
    const now = layer(schema, home, defaults, leads);
    for (const spec of followers)
        out[spec.key] = now[spec.key];
    return out;
}

// The settings fixed.toml sets to a valid value.
function fixedKeys(schema, fixed) {
    return schema.filter(s => valid(s, fixed[s.key])).map(s => s.key);
}

// What config.toml holds: the settings that differ from the base. It keeps what it held (`user`) for
// a fixed setting, so the user's own value is back once the setting is free, for a name the schema
// does not know (another version), and for a wrong value until the setting is changed.
function changes(schema, values, base, fixed = [], user = {}) {
    const out = {};
    const known = schema.map(s => s.key);
    for (const key in user)
        if (!known.includes(key))
            out[key] = user[key];
    for (const spec of schema) {
        const held = spec.key in user;
        const same = JSON.stringify(values[spec.key]) === JSON.stringify(base[spec.key]);
        if (fixed.includes(spec.key) ? held : same && held && !valid(spec, user[spec.key]))
            out[spec.key] = user[spec.key];
        else if (!same && !fixed.includes(spec.key))
            out[spec.key] = values[spec.key];
    }
    return out;
}
