// Off the thread that draws: a calendar of ten years is some megabytes.
import { events } from "ical.mjs";

WorkerScript.onMessage = m => WorkerScript.sendMessage({
        serial: m.serial,
        events: events(m.text, m.from, m.to)
    });
