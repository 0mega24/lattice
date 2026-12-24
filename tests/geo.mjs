// The place a person means, from the answers of open-meteo (services/geo.js).
import { readFileSync } from "node:fs";
import assert from "node:assert/strict";

const { queries, pick } = new Function(`${readFileSync(new URL("../services/geo.js", import.meta.url), "utf8").replace(/^\.pragma.*$/m, "")}; return { queries, pick };`)();
const illinois = { name: "Springfield", admin1: "Illinois", country: "United States", country_code: "US", postcodes: ["62701"] };
const massachusetts = { name: "Springfield", admin1: "Massachusetts", country: "United States", country_code: "US", postcodes: ["01101", "01103"] };
const all = [illinois, massachusetts];
const find = text => queries(text).map(q => pick(q === "Springfield" ? all : q === "01103" ? [massachusetts] : [], text, q)).find(r => r) ?? null;

for (const text of ["Springfield MA", "Springfield, Massachusetts", "Springfield Massachusetts 01103", "springfield ma 01103", "Springfield, MA, USA", "01103"])
    assert.equal(find(text.replace("springfield", "Springfield")), massachusetts, text);
assert.equal(find("Springfield"), illinois); // the first answer, as the search ranks them
assert.equal(find("Springfield, France"), null);
assert.deepEqual(queries("New York NY 10001"), ["New York NY", "New York", "New", "10001"]);
assert.equal(pick([{ name: "Zürich", admin1: "Zurich", country: "Switzerland", country_code: "CH" }], "Zurich Switzerland", "Zurich").name, "Zürich");
console.log("geo: ok");
