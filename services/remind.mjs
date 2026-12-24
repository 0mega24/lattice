// What a typed reminder means: "tomorrow 15:00 call Ana", "in 20 min tea", "every mon 9 standup". Pure, tested by tests/remind.mjs.
// parse gives { text, at, every }: `at` in ms, 0 for a note without a time; `every` is "", "day", "weekday", "week", "month" or "year".
const week = ["sun", "mon", "tue", "wed", "thu", "fri", "sat"], year = ["jan", "feb", "mar", "apr", "may", "jun", "jul", "aug", "sep", "oct", "nov", "dec"];
const weekday = "(sun(?:day)?|mon(?:day)?|tue(?:s(?:day)?)?|wed(?:nesday)?|thu(?:rs?(?:day)?)?|fri(?:day)?|sat(?:urday)?)";
const month = "(jan(?:uary)?|feb(?:ruary)?|mar(?:ch)?|apr(?:il)?|may|june?|july?|aug(?:ust)?|sep(?:t(?:ember)?)?|oct(?:ober)?|nov(?:ember)?|dec(?:ember)?)";

export function parse(typed, now) {
    let text = ` ${typed.trim()} `, date = null, clock = null, every = "", span = null;
    // The first match goes out of the text.
    const take = pattern => {
        const m = new RegExp(`\\s${pattern}(?=\\s)`, "i").exec(text);
        if (m)
            text = text.slice(0, m.index) + " " + text.slice(m.index + m[0].length);
        return m;
    };
    const n = new Date(now), add = days => new Date(n.getFullYear(), n.getMonth(), n.getDate() + days);
    let m = take("in (\\d+(?:[.,]\\d+)?|an?) ?(m|mins?|minutes?|h|hrs?|hours?|d|days?|w|weeks?)");
    if (m) {
        const many = /^a/i.test(m[1]) ? 1 : parseFloat(m[1].replace(",", ".")), unit = m[2][0].toLowerCase();
        if (unit === "m" || unit === "h")
            span = many * (unit === "m" ? 60000 : 3600000);
        else
            date = add(Math.round(many * (unit === "w" ? 7 : 1)));
    }
    if ((m = take(`every (day|weekday|week|month|year)`)))
        every = m[1].toLowerCase();
    else if ((m = take("(daily|weekly|monthly|yearly)")))
        every = { daily: "day", weekly: "week", monthly: "month", yearly: "year" }[m[1].toLowerCase()];
    const named = d => add((week.indexOf(d.slice(0, 3).toLowerCase()) - n.getDay() + 7) % 7);
    let soft = false;
    if (!date) {
        if ((m = take(`every ${weekday}`))) {
            every = "week";
            date = named(m[1]);
            soft = true;
        } else if (take("(?:today|tonight)"))
            date = add(0);
        else if (take("(?:tomorrow|tmrw|tmr)"))
            date = add(1);
        else if ((m = take("(\\d{4})-(\\d\\d?)-(\\d\\d?)")))
            date = new Date(+m[1], m[2] - 1, +m[3]);
        else if ((m = take(`(?:on )?(\\d\\d?)(?:st|nd|rd|th|\\.)? ${month}(?: (\\d{4}))?`)) || (m = take(`(?:on )?${month} (\\d\\d?)(?:st|nd|rd|th)?(?: (\\d{4}))?`))) {
            const swap = /^\D/.test(m[1]), d = +(swap ? m[2] : m[1]), mon = year.indexOf((swap ? m[1] : m[2]).slice(0, 3).toLowerCase());
            date = new Date(m[3] ? +m[3] : n.getFullYear(), mon, d);
            if (!m[3] && date < add(0))
                date = new Date(n.getFullYear() + 1, mon, d);
        } else if ((m = take(`(?:on |next )?${weekday}`))) {
            date = named(m[1]);
            soft = true;
        }
    }
    if ((m = take("(?:at |@ ?)?([01]?\\d|2[0-3]):([0-5]\\d) ?(am|pm)?")) || (m = take("(?:at |@ ?)?(1[0-2]|0?\\d)() ?(am|pm)")) || (m = take("(?:at |@ ?)([01]?\\d|2[0-3])()()")))
        clock = [m[3] ? +m[1] % 12 + (m[3].toLowerCase() === "pm" ? 12 : 0) : +m[1], +(m[2] || 0)];
    else if (take("(?:at )?noon"))
        clock = [12, 0];
    // Behind a day a bare number is the hour: "tomorrow 9".
    else if ((date || every) && (m = /^\s+([01]?\d|2[0-3])(?=\s)/.exec(text))) {
        text = text.slice(m[0].length);
        clock = [+m[1], 0];
    }
    text = text.replace(/\s+/g, " ").trim().replace(/^(?:to|remind me to) /i, "");
    if (span !== null)
        return { text, at: now + span, every };
    if (!date && !clock && !every)
        return { text, at: 0, every: "" };
    const on = date ?? add(0), h = clock ?? [9, 0];
    let at = new Date(on.getFullYear(), on.getMonth(), on.getDate(), h[0], h[1]).getTime();
    if (every && at <= now)
        at = next(at, every, now);
    else if (at <= now && soft)
        at = new Date(on.getFullYear(), on.getMonth(), on.getDate() + 7, h[0], h[1]).getTime();
    else if (at <= now && !date)
        at = new Date(on.getFullYear(), on.getMonth(), on.getDate() + 1, h[0], h[1]).getTime();
    else if (every === "weekday")
        at = next(at - 86400000, every, now);
    return { text, at, every };
}
// When a repeated one comes again, after now.
export function next(at, every, now) {
    const d = new Date(at);
    let to = at;
    for (let i = 1; i < 5000 && (i === 1 || to <= now); i++) {
        const w = every === "week" ? 7 * i : every === "day" || every === "weekday" ? i : 0;
        let t = new Date(d.getFullYear() + (every === "year" ? i : 0), d.getMonth() + (every === "month" ? i : 0), d.getDate() + w, d.getHours(), d.getMinutes());
        // The 31st of a month without one is its last day.
        if (!w && t.getDate() !== d.getDate())
            t = new Date(t.getFullYear(), t.getMonth(), 0, d.getHours(), d.getMinutes());
        if (every === "weekday" && (t.getDay() === 0 || t.getDay() === 6))
            continue;
        to = t.getTime();
    }
    return to;
}
