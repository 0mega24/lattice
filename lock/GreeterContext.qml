import QtQuick
import Quickshell.Services.Greetd

// What LockSurface needs from LockContext, with greetd in place of PAM.
QtObject {
    id: root
    signal failed
    signal launched
    property var session: []
    property string user
    property string status: Tr.t("lock.login")
    // Why the last try did not work: wrong, error or nothing.
    property string trouble: ""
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
        trouble = "";
        status = text;
    }
    function cancel() {
        if (busy)
            Greetd.cancelSession();
        reset(Tr.t("lock.login"));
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
            root.status = message || Tr.t("lock.password");
            root.responseVisible = required && echo;
            root.responseRequired = required;
        }
        function onAuthFailure(message) {
            root.reset(Tr.t("lock.wrong"));
            root.trouble = "wrong";
            root.failed();
        }
        function onError(error) {
            // After a wrong password, greetd also answers Quickshell's cancel with an error.
            if (Greetd.state === GreetdState.Inactive)
                return;
            root.reset(Tr.t("lock.error", {
                error
            }));
            root.trouble = "error";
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
