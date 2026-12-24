pragma ComponentBehavior: Bound
import QtQuick
import qs.config
import qs.theme
import qs.services
import qs.components

// Authenticator: codes from the authix vault, in the ribbon. Views: "list" (default), "add", "edit".
// A field always has the keyboard, so the keys of the rows are Alt chords (see handleKey).
Column {
    id: root
    property var panel
    // The keys go back to the panel.
    signal done
    spacing: 2
    property string view: "list"
    property var editing: null
    property bool sure: false
    property string justCopied: ""
    readonly property var shownAccounts: Authix.accounts.filter(a => Authix.matches(a, search.text))
    readonly property bool open: Authix.available && Authix.initialized && !Authix.locked
    readonly property bool listed: open && view === "list"

    Component.onCompleted: {
        Authix.watching = true;
        search.text = ShellState.authixQuery;
        ShellState.authixQuery = "";
        focusTimer.start();
    }
    Component.onDestruction: {
        Authix.watching = false;
        done();
    }
    // The page loads before the window takes keyboard focus.
    Timer {
        id: focusTimer
        interval: 50
        onTriggered: root.focusInput()
    }
    function focusInput() {
        if (!Authix.initialized)
            initPass.focusInput();
        else if (Authix.locked)
            unlockPass.focusInput();
        else if (view === "list")
            search.focusInput();
        else
            fields()[0].focusInput();
    }
    function fields() {
        return (view === "add" ? [uriField, issuerField, accountField, secretField] : view === "edit" ? [nameField, tagsField] : Authix.initialized ? [] : [initPass, initConfirm]).filter(f => f.visible);
    }
    function show(name) {
        view = name;
        sure = false;
        panel.choose(null);
        focusTimer.restart();
    }
    function edit(account) {
        editing = account;
        nameField.text = account.name;
        tagsField.text = (account.tags ?? []).join(", ");
        show("edit");
    }
    // Alt with a letter or a digit uses the row with that key.
    function handleKey(event) {
        const k = event.key, rows = panel.targets(root), all = fields();
        if (event.modifiers & Qt.AltModifier) {
            const name = String.fromCharCode(k).toLowerCase();
            const hit = rows.find(t => t.key === name);
            const account = panel.chosen?.modelData ?? shownAccounts[0];
            if (hit)
                hit.activate();
            else if (name === "e" && listed && account)
                edit(account);
            // Never typed into the field.
            return hit !== undefined || event.text !== "";
        }
        if ((k === Qt.Key_Tab || k === Qt.Key_Backtab) && all.length > 0) {
            const at = all.findIndex(f => f.input.activeFocus);
            all[(at + (k === Qt.Key_Tab ? 1 : -1) + all.length) % all.length].focusInput();
            return true;
        }
        // The field has done what enter does, unless a row is chosen. Backspace in an empty field stays here.
        return k === Qt.Key_Backspace || (k === Qt.Key_Return || k === Qt.Key_Enter) && !panel.chosen;
    }
    Connections {
        target: Authix
        function onLockedChanged() {
            root.show("list");
        }
        function onInitializedChanged() {
            focusTimer.restart();
        }
        function onCopied(name) {
            root.justCopied = name;
            closeTimer.restart();
        }
    }
    Timer {
        id: closeTimer
        interval: 450
        onTriggered: {
            root.justCopied = "";
            ShellState.close();
        }
    }

    // What there is to say. Never a secret: authix keeps them out of stderr.
    Label {
        x: 14
        width: root.width - 28
        visible: text !== ""
        bottomPadding: 10
        text: Authix.error || (["Locked", "Unlocked"].includes(Authix.message) ? "" : Authix.message) || (!Authix.available ? "Install authix (nix profile install ~/projects/authix#authix, or make install PREFIX=~/.local) and open this again." : !Authix.initialized ? "Make a vault. Its passphrase cannot be recovered." : root.listed && root.shownAccounts.length === 0 ? Authix.accounts.length === 0 ? "No accounts yet: add one or scan a QR code." : "No account has that name." : root.open && root.view === "edit" ? [root.editing?.issuer, root.editing?.account].filter(x => x).join("  ") : "")
        textFormat: Text.PlainText
        color: Authix.error ? Colors.red : Colors.glassDim
        wrapMode: Text.Wrap
        font.pixelSize: root.panel.letters
    }

    // First run.
    Column {
        visible: Authix.available && !Authix.initialized
        width: root.width
        spacing: root.spacing
        RibbonField {
            id: initPass
            panel: root.panel
            password: true
            placeholder: "new passphrase"
            altKeys: event => root.handleKey(event)
            onAccepted: initConfirm.focusInput()
        }
        RibbonField {
            id: initConfirm
            panel: root.panel
            password: true
            placeholder: "the same again"
            altKeys: event => root.handleKey(event)
            onAccepted: if (create.enabled)
                create.activate()
        }
        RibbonRow {
            id: create
            panel: root.panel
            key: "c"
            icon: "check"
            words: "Make the vault"
            enabled: initPass.text.length > 0 && Authix.busy === 0
            onUsed: {
                if (initPass.text !== initConfirm.text)
                    Authix.error = "Passphrases do not match";
                else
                    Authix.init(initPass.text);
                initPass.text = "";
                initConfirm.text = "";
                initPass.focusInput();
            }
        }
    }

    // Locked.
    RibbonField {
        id: unlockPass
        panel: root.panel
        visible: Authix.available && Authix.initialized && Authix.locked
        password: true
        placeholder: "vault passphrase"
        enabled: Authix.busy === 0
        altKeys: event => root.handleKey(event)
        onAccepted: {
            if (text.length === 0)
                return;
            Authix.unlock(text, timeout.timeouts[timeout.index]);
            text = "";
        }
        onEnabledChanged: if (enabled && visible)
            focusInput()
    }
    RibbonChoice {
        id: timeout
        readonly property var timeouts: ["", "15m", "1h", "8h"]
        panel: root.panel
        visible: unlockPass.visible
        key: "t"
        icon: "clock"
        words: "Lock after"
        options: ["default", "15 min", "1 hour", "8 hours"]
    }

    // The accounts.
    RibbonField {
        id: search
        panel: root.panel
        visible: root.listed
        placeholder: "find one of " + Authix.accounts.length
        altKeys: event => root.handleKey(event)
        onAccepted: if (root.shownAccounts.length > 0)
            Authix.copy(root.shownAccounts[0].name)
    }
    Repeater {
        model: root.shownAccounts
        RibbonCode {
            panel: root.panel
            visible: root.listed
            // What enter copies.
            live: index === 0 && !root.panel.chosen
            copied: root.justCopied === modelData.name
            onEdited: root.edit(modelData)
        }
    }
    Item {
        visible: root.listed
        width: 1
        height: 8
    }
    RibbonRow {
        panel: root.panel
        visible: root.listed
        key: "a"
        icon: "plus"
        words: "Add an account"
        onUsed: root.show("add")
    }
    RibbonRow {
        panel: root.panel
        visible: root.open && root.view !== "edit"
        key: "s"
        icon: "crop"
        words: "Scan a QR code on the screen"
        onUsed: Authix.scan()
    }
    RibbonRow {
        panel: root.panel
        visible: root.listed
        key: "l"
        icon: "lock"
        words: "Lock the vault"
        about: {
            const s = Authix.expiresIn;
            if (s < 0)
                return "";
            return "in " + (s >= 3600 ? Math.round(s / 3600) + " h" : s >= 60 ? Math.round(s / 60) + " min" : s + " s");
        }
        onUsed: Authix.lock()
    }

    // Add one.
    Column {
        visible: root.open && root.view === "add"
        width: root.width
        spacing: root.spacing
        Keys.onEscapePressed: root.show("list")
        RibbonRow {
            panel: root.panel
            key: "c"
            icon: "copy"
            words: "Take it from the clipboard"
            onUsed: Authix.add("clipboard")
        }
        RibbonField {
            id: uriField
            panel: root.panel
            password: true
            placeholder: "setup uri (otpauth://…)"
            altKeys: event => root.handleKey(event)
            onAccepted: {
                if (text.length === 0)
                    return;
                Authix.addUri(text);
                text = "";
                root.show("list");
            }
        }
        Label {
            x: 14
            height: root.panel.rowTall
            text: "Or by its setup key"
            font.pixelSize: root.panel.letters
            color: Colors.glassDim
        }
        RibbonField {
            id: issuerField
            panel: root.panel
            placeholder: "issuer (GitHub)"
            altKeys: event => root.handleKey(event)
            onAccepted: accountField.focusInput()
        }
        RibbonField {
            id: accountField
            panel: root.panel
            placeholder: "account"
            altKeys: event => root.handleKey(event)
            onAccepted: secretField.focusInput()
        }
        RibbonField {
            id: secretField
            panel: root.panel
            password: true
            placeholder: "setup key (base32)"
            altKeys: event => root.handleKey(event)
            onAccepted: if (add.enabled)
                add.activate()
        }
        RibbonChoice {
            id: algoField
            panel: root.panel
            key: "g"
            icon: "settings"
            words: "Algorithm"
            options: ["SHA1", "SHA256", "SHA512"]
        }
        RibbonChoice {
            id: digitsField
            panel: root.panel
            key: "d"
            icon: "settings"
            words: "Digits"
            options: ["6", "7", "8"]
        }
        RibbonChoice {
            id: periodField
            readonly property var periods: [30, 60, 15]
            panel: root.panel
            key: "p"
            icon: "settings"
            words: "Period"
            options: ["30 s", "60 s", "15 s"]
        }
        RibbonRow {
            id: add
            panel: root.panel
            key: "a"
            icon: "check"
            words: "Add it"
            enabled: accountField.text.length > 0 && secretField.text.length > 0 && Authix.busy === 0
            onUsed: {
                Authix.addManual(issuerField.text.trim(), accountField.text.trim(), secretField.text, 6 + digitsField.index, periodField.periods[periodField.index], algoField.options[algoField.index]);
                secretField.text = "";
                issuerField.text = "";
                accountField.text = "";
                root.show("list");
            }
        }
    }

    // Name and tags of one.
    Column {
        visible: root.open && root.view === "edit" && root.editing !== null
        width: root.width
        spacing: root.spacing
        Keys.onEscapePressed: root.show("list")
        RibbonField {
            id: nameField
            panel: root.panel
            placeholder: "name"
            altKeys: event => root.handleKey(event)
            onAccepted: if (save.enabled)
                save.activate()
        }
        RibbonField {
            id: tagsField
            panel: root.panel
            placeholder: "tags, with commas between"
            altKeys: event => root.handleKey(event)
            onAccepted: if (save.enabled)
                save.activate()
        }
        RibbonRow {
            id: save
            panel: root.panel
            key: "s"
            icon: "check"
            words: "Save"
            enabled: nameField.text.trim().length > 0 && Authix.busy === 0
            onUsed: {
                Authix.edit(root.editing.name, nameField.text.trim(), tagsField.text.split(",").map(t => t.trim()).filter(t => t.length > 0));
                root.show("list");
            }
        }
        RibbonRow {
            panel: root.panel
            key: "r"
            icon: "trash"
            tone: Colors.red
            words: root.sure ? "Again to remove it for good" : "Remove"
            onUsed: {
                if (root.sure) {
                    Authix.remove(root.editing.name);
                    root.show("list");
                } else {
                    root.sure = true;
                }
            }
        }
    }
}
