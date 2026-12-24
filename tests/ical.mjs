// services/ical.mjs: events of a calendar feed. The machine is in Berlin here.
process.env.TZ = "Europe/Berlin";
import assert from "node:assert";
const { events } = await import("../services/ical.mjs");
const zone = `BEGIN:VTIMEZONE
TZID:America/New_York
BEGIN:DAYLIGHT
TZOFFSETFROM:-0500
TZOFFSETTO:-0400
DTSTART:19700308T020000
RRULE:FREQ=YEARLY;BYMONTH=3;BYDAY=2SU
END:DAYLIGHT
BEGIN:STANDARD
TZOFFSETFROM:-0400
TZOFFSETTO:-0500
DTSTART:19701101T020000
RRULE:FREQ=YEARLY;BYMONTH=11;BYDAY=1SU
END:STANDARD
END:VTIMEZONE
`;
const from = Date.UTC(2026, 11, 1), to = Date.UTC(2026, 11, 31);
const read = (body, a = from, b = to) => events(`BEGIN:VCALENDAR\n${zone}${body.map(e => `BEGIN:VEVENT\nUID:u\n${e}\nEND:VEVENT\n`).join("")}END:VCALENDAR`.replace(/\n/g, "\r\n"), a, b);
const starts = (body, a, b) => read([].concat(body), a, b).map(e => new Date(e.start).toISOString().slice(0, 16));

const one = read(["DTSTART:20261224T150000Z\nDTEND:20261224T160000Z\nSUMMARY:Lunch\\, late\nLOCATION:At\n  home\nBEGIN:VALARM\nTRIGGER:-PT10M\nDTSTART:19990101T000000Z\nEND:VALARM"]);
assert.deepEqual(one, [{ id: "u@1798124400000", title: "Lunch, late", place: "At home", start: Date.UTC(2026, 11, 24, 15), end: Date.UTC(2026, 11, 24, 16), whole: false }]);
assert.deepEqual(starts("DTSTART;VALUE=DATE:20261224"), ["2026-12-23T23:00"], "a whole day starts at midnight here");
assert.equal(read(["DTSTART;VALUE=DATE:20261224"])[0].whole, true);
assert.deepEqual(starts("DTSTART;TZID=America/New_York:20261224T090000"), ["2026-12-24T14:00"], "winter there");
assert.deepEqual(starts("DTSTART;TZID=America/New_York:20260701T090000", Date.UTC(2026, 5, 1), Date.UTC(2026, 7, 1)), ["2026-07-01T13:00"], "summer there");
assert.deepEqual(starts("DTSTART;TZID=America/New_York:20260601T090000\nRRULE:FREQ=WEEKLY;BYDAY=MO", Date.UTC(2026, 9, 30), Date.UTC(2026, 10, 10)), ["2026-11-02T14:00", "2026-11-09T14:00"], "a series keeps its hour when the clocks change");
assert.deepEqual(starts("DTSTART:20261201T100000Z\nRRULE:FREQ=WEEKLY;BYDAY=TU,TH;COUNT=3"), ["2026-12-01T10:00", "2026-12-03T10:00", "2026-12-08T10:00"]);
assert.deepEqual(starts("DTSTART:20261201T100000Z\nRRULE:FREQ=WEEKLY;INTERVAL=2;UNTIL=20261215T100000Z"), ["2026-12-01T10:00", "2026-12-15T10:00"]);
assert.deepEqual(starts("DTSTART:20200110T100000Z\nRRULE:FREQ=MONTHLY;BYDAY=-1FR"), ["2026-12-25T10:00"], "the last friday");
assert.deepEqual(starts("DTSTART:20200131T100000Z\nRRULE:FREQ=MONTHLY"), [], "the 31st, past the end");
assert.deepEqual(starts("DTSTART:20200110T100000Z\nRRULE:FREQ=MONTHLY;BYDAY=MO,TU,WE,TH,FR;BYSETPOS=1"), ["2026-12-01T10:00"], "the first working day");
assert.deepEqual(starts("DTSTART;VALUE=DATE:19801224\nRRULE:FREQ=YEARLY"), ["2026-12-23T23:00"], "a birthday");
assert.equal(starts("DTSTART:20150101T060000Z\nRRULE:FREQ=DAILY").length, 30, "each day");
assert.deepEqual(starts("DTSTART:20261201T100000Z\nRRULE:FREQ=DAILY;COUNT=3\nEXDATE:20261202T100000Z"), ["2026-12-01T10:00", "2026-12-03T10:00"]);
assert.deepEqual(starts(["DTSTART:20261201T100000Z\nRRULE:FREQ=DAILY;COUNT=2", "DTSTART:20261202T120000Z\nRECURRENCE-ID:20261202T100000Z"]), ["2026-12-01T10:00", "2026-12-02T12:00"], "one that was moved");
assert.deepEqual(starts("DTSTART:20261201T100000Z\nSTATUS:CANCELLED"), []);
assert.deepEqual(events("not a calendar", from, to), []);
console.log("ical: ok");
