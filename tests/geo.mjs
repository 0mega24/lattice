// The place a person means, from the answers of open-meteo (services/geo.js).
import { readFileSync } from "node:fs";
import assert from "node:assert/strict";

const { queries, pick } = new Function(`${readFileSync(new URL("../services/geo.js", import.meta.url), "utf8").replace(/^\.pragma.*$/m, "")}; return { queries, pick };`)();
const kansas = { name: "Elkhart", admin1: "Kansas", country: "United States", country_code: "US", postcodes: ["67950"] };
const indiana = { name: "Elkhart", admin1: "Indiana", country: "United States", country_code: "US", postcodes: ["46514", "46516"] };
const all = [kansas, indiana];
const find = text => queries(text).map(q => pick(q === "Elkhart" ? all : q === "46516" ? [indiana] : [], text, q)).find(r => r) ?? null;

for (const text of ["Elkhart IN", "Elkhart, Indiana", "Elkhart Indiana 46516", "elkhart in 46516", "Elkhart, IN, USA", "46516"])
    assert.equal(find(text.replace("elkhart", "Elkhart")), indiana, text);
assert.equal(find("Elkhart"), kansas); // the first answer, as the search ranks them
assert.equal(find("Elkhart, France"), null);
assert.deepEqual(queries("New York NY 10001"), ["New York NY", "New York", "New", "10001"]);
assert.equal(pick([{ name: "Zürich", admin1: "Zurich", country: "Switzerland", country_code: "CH" }], "Zurich Switzerland", "Zurich").name, "Zürich");
console.log("geo: ok");
