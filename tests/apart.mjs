// Things on a screen keep off each other: components/apart.js.
import { readFileSync } from "node:fs";
import assert from "node:assert/strict";

const src = readFileSync(new URL("../components/apart.js", import.meta.url), "utf8").replace(/^\.pragma.*$/m, "");
const { apart, meets } = new Function(`${src}; return { apart, meets };`)();

const room = { x: 12, y: 50, w: 1342, h: 706 }, box = { x: 1000, y: 600, w: 300, h: 80 };
assert.deepEqual(apart(box, [], room, 12), { x: 1000, y: 600 }, "a free one stays");
assert.deepEqual(apart(box, [{ x: 0, y: 0, w: 900, h: 700 }], room, 12), { x: 1000, y: 600 }, "beside another it stays");
const under = { x: 980, y: 640, w: 340, h: 90 };
const at = apart(box, [under], room, 12);
assert.deepEqual(at, { x: 1000, y: 548 }, "up, the nearest way out");
const second = { x: 960, y: 500, w: 380, h: 100 }, next = { ...box, ...apart(box, [under, second], room, 12) };
assert.ok(![under, second].some(t => meets(next, t, 11)), "off both");
assert.ok(next.x >= room.x && next.y >= room.y && next.x + next.w <= room.x + room.w && next.y + next.h <= room.y + room.h, "on the screen");
assert.deepEqual(apart(box, [{ x: 0, y: 0, w: 1366, h: 768 }], room, 12), { x: 1000, y: 600 }, "no room at all");
console.log("apart: ok");
