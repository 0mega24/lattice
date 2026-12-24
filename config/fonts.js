.pragma library
// The font of each use, from the settings: { family, axes, weight, features }. Three come with the shell (fonts/): Geist and Geist Mono
// have an axis for the weight, Recursive also for round (CASL), slant and mono (MONO). Another font takes what it has of them; one
// without axes takes only the weight. The lock and the screenshot tool link to this file.
const uses = ["words", "title", "typed", "key", "code", "clock"];
const bundled = ["Geist", "Geist Mono", "Recursive"];
const files = ["Geist.ttf", "GeistMono.ttf", "Recursive.ttf"];

// `strong`: this use in the weight of a title.
function face(settings, use, strong) {
    const name = use.charAt(0).toUpperCase() + use.slice(1);
    const of = part => settings["font" + name + part] ?? 0;
    const weight = Math.round(use === "clock" ? settings.clockWeight : strong ? settings.fontTitleWeight : of("Weight")) || 400;
    const words = settings.fontSans || bundled[0];
    const family = use === "clock" ? settings.fontClock || words : use === "key" || use === "code" ? settings.fontMono || bundled[1] : words;
    return {
        family,
        // The axis alone makes a bundled font bold; asked for a weight too, Qt thickens it once more.
        weight: bundled.includes(family) ? 400 : weight,
        axes: {
            wght: weight,
            CASL: of("Round"),
            slnt: -of("Slant"),
            CRSV: 0,
            MONO: of("Mono")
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
