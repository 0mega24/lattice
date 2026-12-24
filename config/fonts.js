.pragma library
// The font of each use, from the settings: { family, axes, weight, features }. Three come with the shell (fonts/): Geist and Geist Mono,
// which have an axis for the weight, and 0xProto in bold for the big clock. Another font takes the weight as it can. The lock and the
// screenshot tool use this file too.
const uses = ["words", "title", "typed", "key", "code", "clock"];
const variable = ["Geist", "Geist Mono"];
const files = ["Geist.ttf", "GeistMono.ttf", "0xProto-Bold.otf"];

// `strong`: this use in the weight of a title.
function face(settings, use, strong) {
    const name = use.charAt(0).toUpperCase() + use.slice(1);
    const of = part => settings["font" + name + part] ?? 0;
    const weight = Math.round(use === "clock" ? settings.clockWeight : strong ? settings.fontTitleWeight : of("Weight")) || 400;
    const words = settings.fontSans || variable[0];
    const family = use === "clock" ? settings.fontClock || words : use === "key" || use === "code" ? settings.fontMono || variable[1] : words;
    return {
        family,
        // The axis alone makes a bundled font bold; asked for a weight too, Qt thickens it once more.
        weight: variable.includes(family) ? 400 : weight,
        axes: {
            wght: weight
        },
        // Digits of one width: nothing moves when a number changes.
        features: {
            tnum: 1
        }
    };
}
// All of them: faces.words, and faces.wordsStrong for the same in a title's weight.
function faces(settings) {
    const all = {};
    for (const use of uses) {
        all[use] = face(settings, use, false);
        all[use + "Strong"] = face(settings, use, use !== "clock");
    }
    return all;
}
