import QtQuick
import Quickshell
import Quickshell.Services.Pam

QtObject {
    id: root
    signal unlocked
    // Fires on every failed attempt (the status text alone may not change).
    signal failed
    property string status: "Enter your password to unlock"
    property string pendingResponse: ""
    property bool pending: false
    // What the password does instead of unlocking: suspend, restart, logout or poweroff (LockPower).
    property string action: ""
    readonly property bool busy: pam.active
    // A password was sent and PAM has not answered (responseRequired stays on meanwhile).
    property bool checking: false
    readonly property bool responseRequired: pam.responseRequired
    readonly property bool responseVisible: pam.responseVisible
    function begin() {
        if (!pam.active && !pam.start())
            status = "Could not start authentication";
    }
    function submit(value) {
        checking = true;
        if (pam.responseRequired)
            pam.respond(value);
        else if (!pam.active) {
            pendingResponse = value;
            pending = true;
            if (!pam.start()) {
                pendingResponse = "";
                pending = false;
                checking = false;
                status = "Could not start authentication";
            }
        }
    }
    function cancel() {
        pendingResponse = "";
        pending = false;
        checking = false;
        if (pam.active)
            pam.abort();
        status = "Enter your password to unlock";
    }
    property PamContext pam: PamContext {
        // latticectl picks the service (pam_service in helper/src/lock.rs); without it, the shipped one.
        config: Quickshell.env("QS_LOCK_PAM_SERVICE") || "quickshell"
        configDirectory: Quickshell.env("QS_LOCK_PAM_DIR") || Qt.resolvedUrl("pam").toString().replace("file://", "")
        // PamContext uses the current process user by default.
        onCompleted: result => {
            root.pendingResponse = "";
            root.pending = false;
            root.checking = false;
            if (result === PamResult.Success)
                root.unlocked();
            else if (result !== PamResult.Error) {
                root.status = "Authentication failed. Try again.";
                root.failed();
            }
        }
        onError: error => {
            root.pendingResponse = "";
            root.pending = false;
            root.checking = false;
            root.status = "Authentication error: " + PamError.toString(error);
            root.failed();
        }
        onResponseRequiredChanged: {
            if (responseRequired && root.pending) {
                const response = root.pendingResponse;
                root.pendingResponse = "";
                root.pending = false;
                respond(response);
            }
        }
        onPamMessage: {
            root.status = message || "Password";
            // Another question, such as a one-time code.
            if (!root.pending)
                root.checking = false;
        }
    }
}
