// Reads iCalendar text (RFC 5545), as Google, Nextcloud and others give it: the events between two moments, the repeated ones worked out.
// Pure, tested by tests/ical.mjs. Local times are kept as "wall" numbers: Date.UTC of what the clock on the wall says.
const day = 86400000, names = ["SU", "MO", "TU", "WE", "TH", "FR", "SA"];

function lines(text) {
    return text.replace(/\r?\n[ \t]/g, "").split(/\r?\n/).filter(l => l).map(l => {
        const m = /^([\w-]+)((?:;[\w-]+=(?:"[^"]*"|[^;:]*))*):(.*)$/.exec(l);
        if (!m)
            return null;
        const args = {};
        for (const p of m[2].match(/[\w-]+=(?:"[^"]*"|[^;:]*)/g) ?? [])
            args[p.slice(0, p.indexOf("=")).toUpperCase()] = p.slice(p.indexOf("=") + 1).replace(/"/g, "");
        return { name: m[1].toUpperCase(), args, value: m[3] };
    }).filter(l => l);
}
function wallOf(value) {
    const m = /^(\d{4})(\d\d)(\d\d)(?:T(\d\d)(\d\d)(\d\d)?(Z)?)?/.exec(value);
    return m ? { wall: Date.UTC(+m[1], m[2] - 1, +m[3], +(m[4] ?? 0), +(m[5] ?? 0), +(m[6] ?? 0)), whole: !m[4], utc: !!m[7] } : null;
}
// A wall time of this machine as a moment.
function here(wall) {
    const d = new Date(wall);
    return new Date(d.getUTCFullYear(), d.getUTCMonth(), d.getUTCDate(), d.getUTCHours(), d.getUTCMinutes(), d.getUTCSeconds()).getTime();
}
function offset(value) {
    const m = /^([+-])(\d\d)(\d\d)/.exec(value ?? "");
    return m ? (m[1] === "-" ? -1 : 1) * (m[2] * 60 + +m[3]) * 60000 : 0;
}
// The moment of a wall time in a zone that the calendar describes itself; one it does not know is taken as this machine's.
function moment(time, zone, zones) {
    if (time.utc)
        return time.wall;
    const parts = time.whole ? null : zones[zone];
    if (!parts?.length)
        return here(time.wall);
    let best = null, first = parts[0];
    for (const p of parts) {
        const at = p.rule ? expand(p.rule, p.start, time.wall - 400 * day, time.wall).filter(w => w <= time.wall).pop() : p.start <= time.wall ? p.start : undefined;
        if (at !== undefined && (!best || at > best.at))
            best = { at, to: p.to };
        if (p.start < first.start)
            first = p;
    }
    return time.wall - (best ? best.to : first.from);
}
function ruleOf(value) {
    const r = {};
    for (const part of value.split(";")) {
        const [k, v] = part.split("=");
        r[k?.toUpperCase()] = v;
    }
    const list = k => r[k] ? r[k].split(",") : null;
    return {
        freq: r.FREQ, every: Math.max(1, +(r.INTERVAL ?? 1) || 1), count: r.COUNT ? +r.COUNT : Infinity, until: r.UNTIL ? wallOf(r.UNTIL) : null,
        days: list("BYDAY")?.map(d => ({ nth: parseInt(d) || 0, day: names.indexOf(d.slice(-2)) })) ?? null,
        dates: list("BYMONTHDAY")?.map(Number) ?? null, months: list("BYMONTH")?.map(m => m - 1) ?? null, places: list("BYSETPOS")?.map(Number) ?? null,
        first: Math.max(0, names.indexOf(r.WKST ?? "MO"))
    };
}
// The days of a month that a rule means, as wall times at midnight.
function inMonth(rule, y, m, own) {
    const start = Date.UTC(y, m, 1), n = new Date(Date.UTC(y, m + 1, 0)).getUTCDate(), at = d => start + (d - 1) * day, week = new Date(start).getUTCDay();
    if (rule.dates) {
        const all = rule.dates.map(d => d < 0 ? n + 1 + d : d).filter(d => d >= 1 && d <= n);
        return all.filter(d => !rule.days || rule.days.some(b => b.day === (week + d - 1) % 7)).map(at);
    }
    if (rule.days)
        return rule.days.reduce((all, { nth, day: wanted }) => {
            const found = [];
            for (let d = 1 + (wanted - week + 7) % 7; d <= n; d += 7)
                found.push(at(d));
            return all.concat(nth ? found.slice(nth > 0 ? nth - 1 : nth, nth > 0 ? nth : nth + 1 || undefined) : found);
        }, []);
    return own <= n ? [at(own)] : [];
}
// The wall times of a repeated event from `start`, those between `from` and `to`.
export function expand(rule, start, from, to) {
    const s = new Date(start), midnight = Date.UTC(s.getUTCFullYear(), s.getUTCMonth(), s.getUTCDate()), clock = start - midnight, own = s.getUTCDate();
    const monday = midnight - (s.getUTCDay() - rule.first + 7) % 7 * day, found = [];
    const long = { DAILY: day, WEEKLY: 7 * day, MONTHLY: 28 * day, YEARLY: 365 * day }[rule.freq];
    if (!long)
        return start >= from && start <= to ? [start] : [];
    // Without a count nothing depends on the ones before.
    let step = rule.count === Infinity ? Math.max(0, Math.floor((from - start) / (long * (rule.freq === "MONTHLY" ? 31 / 28 : rule.freq === "YEARLY" ? 1.003 : 1)) / rule.every) - 1) : 0;
    for (let left = rule.count, tries = 0; left > 0 && tries < 20000; step++, tries++) {
        const n = step * rule.every;
        let all, begin;
        if (rule.freq === "DAILY") {
            begin = midnight + n * day;
            all = [begin].filter(d => !rule.days || rule.days.some(b => b.day === new Date(d).getUTCDay()));
        } else if (rule.freq === "WEEKLY") {
            begin = monday + n * 7 * day;
            all = (rule.days ?? [{ day: s.getUTCDay() }]).map(b => begin + (b.day - rule.first + 7) % 7 * day);
        } else if (rule.freq === "MONTHLY") {
            begin = Date.UTC(s.getUTCFullYear(), s.getUTCMonth() + n, 1);
            const d = new Date(begin);
            all = inMonth(rule, d.getUTCFullYear(), d.getUTCMonth(), own);
        } else {
            const y = s.getUTCFullYear() + n;
            begin = Date.UTC(y, 0, 1);
            all = (rule.months ?? [s.getUTCMonth()]).reduce((a, m) => a.concat(inMonth(rule, y, m, own)), []);
        }
        if (begin > to)
            break;
        all.sort((a, b) => a - b);
        if (rule.months)
            all = all.filter(d => rule.months.includes(new Date(d).getUTCMonth()));
        if (rule.places)
            all = rule.places.map(p => all[p > 0 ? p - 1 : all.length + p]).filter(d => d !== undefined).sort((a, b) => a - b);
        for (const d of all) {
            const at = d + clock;
            if (at < start)
                continue;
            if (left-- <= 0 || at > to)
                return found;
            if (at >= from)
                found.push(at);
        }
    }
    return found;
}
function plain(text) {
    return (text ?? "").replace(/\\n/gi, " ").replace(/\\([,;\\])/g, "$1").replace(/\s+/g, " ").trim();
}
function length(value) {
    const m = /^P(?:(\d+)W)?(?:(\d+)D)?(?:T(?:(\d+)H)?(?:(\d+)M)?(?:(\d+)S)?)?$/.exec(value ?? "");
    return m ? ((+(m[1] ?? 0) * 7 + +(m[2] ?? 0)) * 24 * 3600 + +(m[3] ?? 0) * 3600 + +(m[4] ?? 0) * 60 + +(m[5] ?? 0)) * 1000 : 0;
}
// [{id, title, place, start, end, whole}], by start; `whole`: the day, not a time of it.
export function events(text, from, to) {
    const zones = {}, all = [], stack = [];
    let zone = "", part = null, event = null;
    for (const l of lines(text)) {
        if (l.name === "BEGIN") {
            stack.push(l.value);
            if (l.value === "VEVENT")
                event = { gone: [], more: [] };
            else if (l.value === "STANDARD" || l.value === "DAYLIGHT")
                part = {};
        } else if (l.name === "END") {
            stack.pop();
            if (l.value === "VEVENT" && event)
                all.push(event), event = null;
            else if (part && (l.value === "STANDARD" || l.value === "DAYLIGHT"))
                (zones[zone] = zones[zone] ?? []).push(part), part = null;
        } else if (part) {
            if (l.name === "DTSTART")
                part.start = wallOf(l.value)?.wall ?? 0;
            else if (l.name === "TZOFFSETTO")
                part.to = offset(l.value);
            else if (l.name === "TZOFFSETFROM")
                part.from = offset(l.value);
            else if (l.name === "RRULE")
                part.rule = ruleOf(l.value);
        } else if (l.name === "TZID" && stack[stack.length - 1] === "VTIMEZONE") {
            zone = l.value;
        } else if (event && stack[stack.length - 1] === "VEVENT") {
            const time = () => Object.assign({ zone: l.args.TZID }, wallOf(l.value));
            if (l.name === "DTSTART")
                event.start = time();
            else if (l.name === "DTEND")
                event.end = time();
            else if (l.name === "DURATION")
                event.length = length(l.value);
            else if (l.name === "RRULE")
                event.rule = ruleOf(l.value);
            else if (l.name === "EXDATE" || l.name === "RDATE")
                for (const v of l.value.split(",")) {
                    const t = wallOf(v);
                    if (t)
                        event[l.name === "EXDATE" ? "gone" : "more"].push(Object.assign({ zone: l.args.TZID }, t));
                }
            else if (l.name === "RECURRENCE-ID")
                event.instead = time();
            else if (["UID", "SUMMARY", "LOCATION", "STATUS"].includes(l.name))
                event[l.name.toLowerCase()] = l.value;
        }
    }
    const at = t => moment(t, t.zone, zones), out = [];
    // One of a series that was moved or changed is an event of its own.
    const changed = new Set(all.filter(e => e.instead?.wall !== undefined).map(e => e.uid + "@" + at(e.instead)));
    for (const e of all) {
        if (e.start?.wall === undefined || e.status === "CANCELLED")
            continue;
        const own = at(e.start), long = e.end?.wall !== undefined ? Math.max(0, at(e.end) - own) : e.length ?? (e.start.whole ? day : 0);
        const gone = new Set(e.gone.map(at));
        // A rule in UTC repeats there; its days around the ends are cut below.
        const walls = e.rule && !e.instead ? expand(e.rule, e.start.wall, from - long - 2 * day, to + 2 * day) : [e.start.wall];
        const end = e.rule?.until ? e.rule.until.whole ? here(e.rule.until.wall) + day - 1 : moment(e.rule.until, e.start.zone, zones) : Infinity;
        for (const start of new Set(walls.map(wall => at(Object.assign({}, e.start, { wall }))).filter(s => s <= end).concat(e.more.map(at)))) {
            if (gone.has(start) || !e.instead && changed.has(e.uid + "@" + start) || start > to || start + long < from || long > 0 && start + long === from)
                continue;
            out.push({ id: `${e.uid}@${start}`, title: plain(e.summary), place: plain(e.location), start, end: start + long, whole: e.start.whole });
        }
    }
    return out.sort((a, b) => a.start - b.start || b.whole - a.whole);
}
