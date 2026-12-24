// Names of sound outputs without the name of their card (services/soundnames.js).
import { readFileSync } from "node:fs";
import assert from "node:assert/strict";

const short = new Function(`${readFileSync(new URL("../services/soundnames.js", import.meta.url), "utf8").replace(/^\.pragma.*$/m, "")}; return short;`)();
const card = "Raptor Lake-P/U/H cAVS ", all = [card + "HDMI / DisplayPort 1 Output", card + "HDMI / DisplayPort 2 Output", card + "Speaker", "FiiO BTR5"];
assert.deepEqual(all.map(n => short(n, all)), ["HDMI / DisplayPort 1 Output", "HDMI / DisplayPort 2 Output", "Speaker", "FiiO BTR5"]);
assert.deepEqual(all.slice(0, 2).map(n => short(n, all.slice(0, 2))), ["DisplayPort 1 Output", "DisplayPort 2 Output"]);
assert.equal(short("USB Audio", ["USB Audio", "USB Audio Microphone"]), "Audio");
assert.equal(short("Speaker", ["Speaker", "Speaker"]), "Speaker");
console.log("soundnames: ok");
