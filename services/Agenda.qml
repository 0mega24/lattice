pragma Singleton
pragma ComponentBehavior: Bound
import QtQuick
import Quickshell
import Quickshell.Io
import qs.config
import "remind.mjs" as Remind

// What is to come: reminders, which the shell keeps itself (Store.reminders), and the events of the calendars in Config.calendarFeeds,
// which it only reads. A reminder that is due is told and stays until it is done, also after a restart; a note has no time.
Singleton {
    id: root
    // [{id, text, at, every, rung}], `at` 0 for a note; `rung`: it was due.
    readonly property var reminders: Store.reminders
    // [{id, title, place, start, end, whole}]
    property var events: []
    property string error: ""

    // Midnight of a day, `days` from the one of `t`.
    function dayOf(t, days) {
        const d = new Date(t);
        return new Date(d.getFullYear(), d.getMonth(), d.getDate() + (days ?? 0)).getTime();
    }
    // Of an event that repeats only the next one.
    // [{id, kind, text, at, whole, late, every}], `kind` is "reminder", "note" or "event". What is late and the notes come first.
    readonly property var next: {
        const now = Clock.date.getTime(), seen = {};
        const mine = reminders.map(r => ({
                    id: r.id,
                    kind: r.at ? "reminder" : "note",
                    text: r.text,
                    at: r.at,
                    whole: false,
                    late: r.rung,
                    every: r.every
                }));
        const theirs = events.filter(e => e.end > now || e.start >= now).filter(e => {
            const uid = e.id.replace(/@\d+$/, ""), first = !seen[uid];
            seen[uid] = true;
            return first;
        }).map(e => ({
                    id: e.id,
                    kind: "event",
                    text: e.title,
                    at: e.start,
                    whole: e.whole,
                    late: false,
                    every: ""
                }));
        return mine.concat(theirs).sort((a, b) => b.late - a.late || a.at - b.at);
    }
    // The same for one day, past or to come.
    function on(day) {
        const from = dayOf(day), to = dayOf(day, 1);
        const theirs = events.filter(e => e.start < to && (e.end > from || e.start >= from)).map(e => ({
                    id: e.id,
                    kind: "event",
                    text: e.title,
                    at: e.start,
                    whole: e.whole || e.start < from,
                    late: false,
                    every: ""
                }));
        return next.filter(n => n.kind === "reminder" && n.at >= from && n.at < to).concat(theirs).sort((a, b) => a.at - b.at);
    }
    // The days with something on them, as {midnight: true}.
    readonly property var busy: {
        const days = {};
        for (const r of reminders)
            if (r.at)
                days[dayOf(r.at)] = true;
        for (const e of events)
            for (let d = dayOf(e.start), n = 0; n < 62 && (d < e.end || n === 0); d = dayOf(d, 1), n++)
                days[d] = true;
        return days;
    }
    // When it is, short: the hour today, the day in this week, else the date.
    function when(item) {
        if (item.kind === "note")
            return Tr.t("agenda.note");
        const d = new Date(item.at), today = dayOf(Clock.date), hour = item.whole ? "" : Qt.formatTime(d, Config.use24Hour ? "HH:mm" : "h:mm ap");
        const days = Math.round((dayOf(item.at) - today) / 86400000);
        if (days === 0 || item.whole && days < 0)
            return hour || Tr.t("agenda.today");
        return `${Tr.date(d, days > 0 && days < 7 ? "ddd" : "d MMM")} ${hour}`.trim();
    }

    // What the typed words mean; `day` where they name none.
    function read(typed, day) {
        const d = day ? new Date(day) : null;
        return Remind.parse((d ? `${d.getFullYear()}-${d.getMonth() + 1}-${d.getDate()} ` : "") + typed, Date.now());
    }
    function add(typed, day) {
        const r = read(typed, day);
        if (!r.text)
            return null;
        const one = {
            id: Date.now().toString(36) + Math.floor(Math.random() * 1296).toString(36),
            text: r.text,
            at: r.at,
            every: r.every,
            rung: false
        };
        Store.reminders = reminders.concat([one]);
        return one;
    }
    function change(id, to) {
        Store.reminders = reminders.map(r => r.id === id ? Object.assign({}, r, to) : r);
    }
    // A repeated one comes back, the others go.
    function done(id) {
        const r = reminders.find(o => o.id === id);
        if (!r)
            return;
        Notifs.untell("reminder:" + id);
        if (r.every)
            change(id, {
                at: Remind.next(r.at, r.every, Date.now()),
                rung: false
            });
        else
            Store.reminders = reminders.filter(o => o.id !== id);
    }
    function remove(id) {
        Notifs.untell("reminder:" + id);
        Store.reminders = reminders.filter(o => o.id !== id);
    }
    function later(id, minutes) {
        Notifs.untell("reminder:" + id);
        // A repeated one keeps its time: this once, as one of its own.
        const r = reminders.find(o => o.id === id);
        if (r?.every) {
            done(id);
            Store.reminders = reminders.concat([Object.assign({}, r, {
                    id: r.id + "+",
                    at: Date.now() + minutes * 60000,
                    every: "",
                    rung: false
                })]);
        } else
            change(id, {
                at: Date.now() + minutes * 60000,
                rung: false
            });
    }

    // What was told since the shell started.
    property var told: ({})
    function tick() {
        if (!Store.ready)
            return;
        const now = Date.now();
        if (reminders.some(r => r.at && !r.rung && r.at <= now))
            Store.reminders = reminders.map(r => r.at && !r.rung && r.at <= now ? Object.assign({}, r, {
                    rung: true
                }) : r);
        for (const r of reminders) {
            const key = `${r.id}@${r.at}`;
            if (!r.rung || told[key])
                continue;
            told[key] = true;
            Notifs.tell({
                key: "reminder:" + r.id,
                appName: Tr.t("agenda.reminder"),
                sign: "bell",
                summary: r.text,
                body: now - r.at > 120000 ? when({
                    kind: "reminder",
                    at: r.at
                }) : "",
                stays: true,
                actions: [
                    {
                        identifier: "done",
                        text: Tr.t("agenda.done"),
                        invoke: () => root.done(r.id)
                    },
                    {
                        identifier: "later",
                        text: Tr.t("agenda.later"),
                        invoke: () => root.later(r.id, 10)
                    }
                ]
            });
        }
        for (const e of events) {
            const lead = Config.calendarNotice * 60000;
            if (e.start <= now)
                Notifs.untell("event:" + e.id);
            else if (lead && !e.whole && e.start - lead <= now && !told[e.id]) {
                told[e.id] = true;
                Notifs.tell({
                    key: "event:" + e.id,
                    appName: Tr.t("agenda.calendar"),
                    sign: "calendar",
                    summary: e.title,
                    body: [when({
                            kind: "event",
                            at: e.start
                        }), e.place].filter(w => w).join(", "),
                    stays: true,
                    actions: []
                });
            }
        }
    }
    onRemindersChanged: Qt.callLater(tick)
    onEventsChanged: Qt.callLater(tick)
    Connections {
        target: Store
        function onReadyChanged() {
            root.tick();
        }
    }
    Connections {
        target: Clock
        function onDateChanged() {
            root.tick();
        }
    }
    // One "in 5 min" is not on a full minute.
    Timer {
        readonly property var due: root.reminders.filter(r => r.at && !r.rung).map(r => r.at).concat([Infinity]).reduce((a, b) => Math.min(a, b))
        // Not from Clock.date alone: that one stands still for a minute.
        readonly property real away: Clock.date ? due - Date.now() : 0
        interval: Math.max(200, Math.min(60000, away))
        running: away < 120000
        repeat: true
        onTriggered: root.tick()
    }

    // The calendars. An address goes to curl on its input: it is a secret, and the arguments of a program are open to all users.
    readonly property var feeds: Config.calendarFeeds.split(/\s+/).filter(f => f)
    onFeedsChanged: fetch()
    Component.onCompleted: fetch()
    function fetch() {
        if (feeds.length === 0) {
            events = [];
            error = "";
            return;
        }
        reader.running = false;
        reader.running = true;
    }
    Timer {
        interval: Config.calendarEvery * 60000
        running: root.feeds.length > 0
        repeat: true
        onTriggered: root.fetch()
    }
    Connections {
        target: Network
        function onPrimaryChanged() {
            if (Network.primary)
                root.fetch();
        }
    }
    Connections {
        target: Clock
        function onWoke() {
            root.fetch();
        }
    }
    Process {
        id: reader
        stdinEnabled: true
        // An address, an .ics file, or a file with addresses.
        command: ["sh", "-c", 'get() { a=$1; case $a in webcal://*) a=https://${a#webcal://};; esac
            case $a in *[\\"]*) return 1;; https://*|http://*) printf "url = \\"%s\\"\\n" "$a" | curl -fsSL --proto-redir =https,http --max-time 30 --max-filesize 30000000 -K - && echo;; *) return 1;; esac; }
            bad=0
            while IFS= read -r a && [ -n "$a" ]; do
                case $a in "~/"*) a=$HOME/${a#"~/"};; esac
                case $a in /*) if [ "$(head -c 15 "$a")" = BEGIN:VCALENDAR ]; then cat "$a"; echo; elif [ -r "$a" ]; then
                        while IFS= read -r b || [ -n "$b" ]; do [ -z "$b" ] || get "$b" || bad=1; done < "$a"; else bad=1; fi;;
                    *) get "$a" || bad=1;; esac
            done; exit $bad']
        onStarted: write(root.feeds.join("\n") + "\n\n")
        // Without what came from curl: it may have the address in it.
        onExited: code => root.error = code ? Tr.t("agenda.error") : ""
        stdout: StdioCollector {
            onStreamFinished: {
                if (!text.includes("BEGIN:VCALENDAR"))
                    return;
                const d = Clock.date;
                worker.serial++;
                worker.sendMessage({
                    serial: worker.serial,
                    text,
                    from: new Date(d.getFullYear(), d.getMonth() - 1, 1).getTime(),
                    to: new Date(d.getFullYear(), d.getMonth() + 13, 1).getTime()
                });
            }
        }
    }
    WorkerScript {
        id: worker
        property int serial: 0
        source: "calendar.mjs"
        onMessage: m => {
            if (m.serial === serial)
                root.events = m.events;
        }
    }
}
