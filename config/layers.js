.pragma library
// Setting values in layers: the defaults of data/settings.json, then defaults.json (home-manager
// or by hand), then config.json (what the shell saves), then fixed.json (home-manager: final). Pure functions, tested by tests/config.mjs.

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
        return Array.isArray(value) && !(value.length < spec.min) && (!spec.choices || value.every(v => spec.choices.some(c => c[0] === v)));
    }
    return false;
}

// "~/x" in a path setting is the home folder.
function expand(spec, value, home) {
    return spec.type === "path" && value.startsWith("~/") ? home + value.slice(1) : value;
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
        out[spec.key] = expand(spec, value, home);
    }
    return out;
}

// The settings fixed.json sets to a valid value.
function fixedKeys(schema, fixed) {
    return schema.filter(s => valid(s, fixed[s.key])).map(s => s.key);
}

// What config.json holds: only the settings that differ from the base. For a fixed setting it
// keeps what it held (`user`), so the user's own value is back once the setting is free.
function changes(schema, values, base, fixed = [], user = {}) {
    const out = {};
    for (const spec of schema)
        if (fixed.includes(spec.key)) {
            if (spec.key in user)
                out[spec.key] = user[spec.key];
        } else if (JSON.stringify(values[spec.key]) !== JSON.stringify(base[spec.key]))
            out[spec.key] = values[spec.key];
    return out;
}
