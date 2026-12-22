import QtQuick
import Quickshell.Services.Greetd

// What LockSurface needs from LockContext, with greetd in place of PAM.
QtObject {
    id: root
    signal failed
    signal launched
    property var session: []
    property string user
    property string status: "Enter your password to log in"
    property string pending: ""
    property bool responseRequired: false
    property bool responseVisible: false
    readonly property bool busy: Greetd.state !== GreetdState.Inactive

    function submit(value) {
        if (responseRequired) {
            responseRequired = false;
            Greetd.respond(value);
        } else if (!busy) {
            pending = value;
            Greetd.createSession(user);
        }
    }
    function reset(text) {
        pending = "";
        responseRequired = false;
        responseVisible = false;
        status = text;
    }
    function cancel() {
        if (busy)
            Greetd.cancelSession();
        reset("Enter your password to log in");
    }
    property Connections greetd: Connections {
        target: Greetd
        function onAuthMessage(message, error, required, echo) {
            if (required && !echo && root.pending !== "") {
                const response = root.pending;
                root.pending = "";
                Greetd.respond(response);
                return;
            }
            root.status = message || "Password";
            root.responseVisible = required && echo;
            root.responseRequired = required;
        }
        function onAuthFailure(message) {
            root.reset("Authentication failed. Try again.");
            root.failed();
        }
        function onError(error) {
            // After a wrong password, greetd also answers Quickshell's cancel with an error.
            if (Greetd.state === GreetdState.Inactive)
                return;
            root.reset("Authentication error: " + error);
            root.failed();
        }
        function onReadyToLaunch() {
            // Not the default quit: `launched` must run first.
            Greetd.launch(root.session, [], false);
        }
        function onLaunched() {
            root.launched();
        }
    }
}
