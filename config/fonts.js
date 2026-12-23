.pragma library
// The font of each use, from the settings: { family, axes, weight }. The bundled font (fonts/Recursive.ttf)
// has axes: weight, round (CASL), slant and mono (MONO). Another font takes what it has of them; one
// without axes takes only the weight. The lock and the screenshot tool link to this file.
const uses = ["words", "title", "typed", "key", "code", "clock"];
const bundled = "Recursive";

// `strong`: this use in the weight of a title.
function face(settings, use, strong) {
    const name = use.charAt(0).toUpperCase() + use.slice(1);
    const of = part => settings["font" + name + part] ?? 0;
    const weight = Math.round(use === "clock" ? settings.clockWeight : strong ? settings.fontTitleWeight : of("Weight")) || 400;
    const words = settings.fontSans || bundled;
    const family = use === "clock" ? settings.fontClock || words : use === "key" || use === "code" ? settings.fontMono || words : words;
    return {
        family,
        // The axis alone makes the bundled font bold; asked for a weight too, Qt thickens it once more.
        weight: family === bundled ? 400 : weight,
        axes: {
            wght: weight,
            CASL: of("Round"),
            slnt: -of("Slant"),
            CRSV: 0,
            MONO: of("Mono")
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
