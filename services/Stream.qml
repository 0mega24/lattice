import QtQuick
import Quickshell
import Quickshell.Io

// The connection to Shale's event stream: one JSON object on each line, both ways. It comes back by itself,
// after a pause that doubles until Shale has sent its state.
Socket {
    id: root
    // A `full` or a `patch`.
    signal received(var message)

    readonly property int protocol: 1
    readonly property int shortest: 250
    readonly property int longest: 8000
    property int pause: shortest
    // True from the first state until the connection ends.
    property bool ready: false
    property int count: 0
    // Commands without an answer yet: id -> {args, then}.
    property var asked: ({})

    // Runs a command, `args` as for shalec. `then` gets the answer: {ok, output or error}.
    function run(args, then) {
        const id = String(++count);
        asked[id] = {
            args,
            then
        };
        if (ready)
            send({
                type: "do",
                id,
                args
            });
        else
            answer(id, {
                ok: false,
                error: "no connection"
            });
    }
    function send(message) {
        write(JSON.stringify(message) + "\n");
        flush();
    }
    function answer(id, message) {
        const command = asked[id];
        delete asked[id];
        if (!message.ok)
            console.warn("shale:", command?.args.join(" "), "-", message.error);
        command?.then?.(message);
    }
    function read(line) {
        let message;
        try {
            message = JSON.parse(line);
        } catch (e) {
            console.warn("shale: not JSON:", line.slice(0, 200));
            return;
        }
        switch (message.type) {
        case "hello":
            if (message.protocol === protocol)
                send({
                    type: "watch"
                });
            else
                console.warn("shale: the stream has protocol", message.protocol, "and this shell reads", protocol);
            break;
        case "full":
            received(message);
            ready = true;
            pause = shortest;
            break;
        case "patch":
            received(message);
            break;
        case "done":
            answer(message.id, message);
            break;
        case "error":
            console.warn("shale:", message.message);
        }
    }

    path: Quickshell.env("SHALE_STREAM") || (Quickshell.env("XDG_RUNTIME_DIR") || "/tmp") + "/shale-stream"
    connected: true
    parser: SplitParser {
        onRead: line => root.read(line)
    }
    onError: again.start()
    onConnectionStateChanged: {
        if (connected)
            return;
        // Without this Socket connects again at once, also to a Shale that refuses it each time.
        connected = false;
        ready = false;
        for (const id of Object.keys(asked))
            answer(id, {
                ok: false,
                error: "the connection ended"
            });
        again.start();
    }
    property Timer again: Timer {
        interval: root.pause
        onTriggered: {
            root.pause = Math.min(root.longest, root.pause * 2);
            root.connected = true;
        }
    }
}
