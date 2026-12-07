pragma ComponentBehavior: Bound
import QtQuick
import QtQuick.Layouts
import QtQuick.Shapes
import qs.config
import qs.theme
import qs.services
import qs.components

// Authenticator: codes from the authix vault. Views: "list" (default), "add", "edit".
// A field always has the keyboard, so row keys are Alt chords (see handleKey).
Panel {
    id: root
    title: view === "add" ? "add account" : view === "edit" ? "edit account" : "authenticator"
    implicitWidth: Theme.panelRegular
    keys: !Authix.initialized || Authix.locked ? [["↵", Authix.initialized ? "unlock" : "next"], ["esc", "close"]] : view === "list" ? [["↵", "copy"], ["↑↓", "move"], ["alt 1-9", "copy"], ["esc", "close"]] : [["↵", view === "add" ? "add" : "save"], ["esc", "back"]]
    property string view: "list"
    property var editing: null
    property string confirmRemove: ""
    property string justCopied: ""
    property int current: 0
    readonly property var shownAccounts: Authix.accounts.filter(a => Authix.matches(a, search.text))
    readonly property bool open: Authix.available && Authix.initialized && !Authix.locked

    Component.onCompleted: {
        Authix.watching = true;
        search.text = ShellState.authixQuery;
        ShellState.authixQuery = "";
        focusTimer.start();
    }
    Component.onDestruction: Authix.watching = false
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
    }
    function showList() {
        view = "list";
        focusTimer.restart();
    }
    function edit(account) {
        editing = account;
        confirmRemove = "";
        view = "edit";
    }
    // Alt+letter or Alt+digit activates the row with that key chip; arrows move
    // the selected account. Backspace in an empty field must not go back a panel.
    function handleKey(event) {
        if (event.modifiers & Qt.AltModifier) {
            const name = "alt " + String.fromCharCode(event.key).toLowerCase();
            const hit = targets().find(t => t.key === name);
            if (hit)
                hit.activate();
            return hit !== undefined;
        }
        if (open && view === "list" && (event.key === Qt.Key_Down || event.key === Qt.Key_Up)) {
            const n = Math.max(1, shownAccounts.length);
            current = (current + (event.key === Qt.Key_Down ? 1 : n - 1)) % n;
            return true;
        }
        return event.key === Qt.Key_Backspace;
    }
    Connections {
        target: Authix
        function onLockedChanged() {
            root.showList();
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

    // Status and errors. Never shows secrets: authix keeps them out of stderr.
    Label {
        Layout.fillWidth: true
        Layout.leftMargin: 10
        visible: text.length > 0
        text: Authix.error || Authix.message
        color: Authix.error ? Colors.red : Colors.dim
        wrapMode: Text.WordWrap
        font.pixelSize: Theme.textSmall
    }

    // Missing CLI.
    Label {
        visible: !Authix.available
        Layout.fillWidth: true
        Layout.margins: 10
        text: "Install authix (nix profile install ~/projects/authix#authix, or make install PREFIX=~/.local) and reopen this panel."
        wrapMode: Text.WordWrap
        color: Colors.dim
    }

    // First run: create the vault.
    ColumnLayout {
        visible: Authix.available && !Authix.initialized
        Layout.fillWidth: true
        Layout.margins: 6
        spacing: 6
        Label {
            Layout.fillWidth: true
            text: "Create an encrypted vault. The passphrase cannot be recovered."
            wrapMode: Text.WordWrap
            color: Colors.dim
        }
        Field {
            id: initPass
            Layout.fillWidth: true
            password: true
            placeholder: "new passphrase"
            altKeys: event => root.handleKey(event)
            onAccepted: initConfirm.focusInput()
        }
        Field {
            id: initConfirm
            Layout.fillWidth: true
            password: true
            placeholder: "repeat passphrase"
            altKeys: event => root.handleKey(event)
            onAccepted: createButton.activate()
        }
        Button {
            id: createButton
            Layout.alignment: Qt.AlignRight
            text: "create vault"
            kind: "primary"
            enabled: initPass.text.length > 0 && Authix.busy === 0
            onClicked: {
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
    Field {
        id: unlockPass
        visible: Authix.available && Authix.initialized && Authix.locked
        Layout.fillWidth: true
        Layout.margins: 6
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
    Choice {
        id: timeout
        readonly property var timeouts: ["", "15m", "1h", "8h"]
        visible: unlockPass.visible
        key: "alt t"
        icon: "lock"
        label: "Lock after"
        options: ["default", "15 min", "1 hour", "8 hours"]
    }

    // Unlocked: search and accounts.
    Field {
        id: search
        visible: root.open && root.view === "list"
        Layout.fillWidth: true
        Layout.margins: 6
        placeholder: "search " + Authix.accounts.length + " accounts"
        altKeys: event => root.handleKey(event)
        onTextChanged: root.current = 0
        onAccepted: {
            const a = root.shownAccounts[root.current];
            if (a)
                Authix.copy(a.name);
        }
    }
    Flickable {
        id: scroller
        visible: search.visible
        Layout.fillWidth: true
        Layout.preferredHeight: Math.min(9 * (Theme.rowHeight + Theme.mini), Math.max(Theme.rowHeight, contentHeight))
        contentHeight: accounts.implicitHeight
        clip: true
        boundsBehavior: Flickable.StopAtBounds
        ColumnLayout {
            id: accounts
            width: scroller.width
            spacing: Theme.mini
            Repeater {
                model: root.shownAccounts
                AccountRow {}
            }
        }
        Label {
            anchors.centerIn: parent
            visible: root.shownAccounts.length === 0
            text: Authix.accounts.length === 0 ? "No accounts yet. Add one or scan a QR code." : "No matches"
            color: Colors.dim
        }
    }
    Rectangle {
        visible: search.visible
        Layout.fillWidth: true
        Layout.topMargin: 4
        Layout.bottomMargin: 4
        implicitHeight: 1
        color: Colors.rule
    }
    Entry {
        visible: search.visible
        key: "alt a"
        icon: "plus"
        label: "Add account"
        chevron: true
        onActivated: root.view = "add"
    }
    Entry {
        visible: search.visible
        key: "alt s"
        icon: "crop"
        label: "Scan a QR code on screen"
        onActivated: Authix.scan()
    }
    Entry {
        visible: root.open
        key: "alt l"
        icon: "lock"
        label: "Lock vault"
        value: {
            const s = Authix.expiresIn;
            if (s < 0)
                return "no timeout";
            return "in " + (s >= 3600 ? Math.round(s / 3600) + " h" : s >= 60 ? Math.round(s / 60) + " min" : s + " s");
        }
        onActivated: Authix.lock()
    }

    // Add account.
    ColumnLayout {
        visible: root.open && root.view === "add"
        Layout.fillWidth: true
        spacing: Theme.mini
        Keys.onEscapePressed: root.showList()
        onVisibleChanged: if (visible)
            uriField.focusInput()
        Entry {
            key: "alt s"
            icon: "crop"
            label: "Scan screen"
            onActivated: Authix.scan()
        }
        Entry {
            key: "alt c"
            icon: "copy"
            label: "From clipboard"
            onActivated: Authix.add("clipboard")
        }
        Field {
            id: uriField
            Layout.fillWidth: true
            Layout.margins: 6
            password: true
            placeholder: "setup uri (otpauth://…)"
            altKeys: event => root.handleKey(event)
            onAccepted: {
                if (text.length === 0)
                    return;
                Authix.addUri(text);
                text = "";
                root.showList();
            }
        }
        Label {
            Layout.leftMargin: 10
            text: "Or enter the setup key"
            color: Colors.dim
            font.pixelSize: Theme.textSmall
        }
        RowLayout {
            Layout.fillWidth: true
            Layout.margins: 6
            spacing: Theme.gap
            Field {
                id: issuerField
                Layout.fillWidth: true
                placeholder: "issuer (GitHub)"
                altKeys: event => root.handleKey(event)
            }
            Field {
                id: accountField
                Layout.fillWidth: true
                placeholder: "account"
                altKeys: event => root.handleKey(event)
            }
        }
        Field {
            id: secretField
            Layout.fillWidth: true
            Layout.leftMargin: 6
            Layout.rightMargin: 6
            password: true
            placeholder: "setup key (base32)"
            altKeys: event => root.handleKey(event)
            onAccepted: manualButton.activate()
        }
        Choice {
            id: algoField
            key: "alt g"
            label: "Algorithm"
            options: ["SHA1", "SHA256", "SHA512"]
        }
        Choice {
            id: digitsField
            key: "alt d"
            label: "Digits"
            options: ["6", "7", "8"]
        }
        Choice {
            id: periodField
            readonly property var periods: [30, 60, 15]
            key: "alt p"
            label: "Period"
            options: ["30 s", "60 s", "15 s"]
        }
        Button {
            id: manualButton
            Layout.alignment: Qt.AlignRight
            Layout.margins: 6
            text: "add"
            kind: "primary"
            enabled: accountField.text.length > 0 && secretField.text.length > 0 && Authix.busy === 0
            onClicked: {
                Authix.addManual(issuerField.text.trim(), accountField.text.trim(), secretField.text, 6 + digitsField.index, periodField.periods[periodField.index], algoField.options[algoField.index]);
                secretField.text = "";
                issuerField.text = "";
                accountField.text = "";
                root.showList();
            }
        }
    }

    // Edit name and tags.
    ColumnLayout {
        visible: root.open && root.view === "edit" && root.editing !== null
        Layout.fillWidth: true
        spacing: Theme.mini
        Keys.onEscapePressed: root.showList()
        onVisibleChanged: {
            if (!visible || !root.editing)
                return;
            nameField.text = root.editing.name;
            tagsField.text = (root.editing.tags ?? []).join(", ");
            nameField.focusInput();
        }
        Label {
            Layout.fillWidth: true
            Layout.leftMargin: 10
            text: [root.editing?.issuer, root.editing?.account].filter(x => x).join(" · ")
            color: Colors.dim
        }
        Field {
            id: nameField
            Layout.fillWidth: true
            Layout.margins: 6
            placeholder: "name"
            altKeys: event => root.handleKey(event)
            onAccepted: saveButton.activate()
        }
        Field {
            id: tagsField
            Layout.fillWidth: true
            Layout.leftMargin: 6
            Layout.rightMargin: 6
            placeholder: "tags, separated by commas"
            altKeys: event => root.handleKey(event)
            onAccepted: saveButton.activate()
        }
        RowLayout {
            Layout.fillWidth: true
            Layout.margins: 6
            Button {
                id: removeButton
                readonly property bool armed: root.confirmRemove === root.editing?.name
                icon: "trash"
                text: armed ? "remove permanently" : "remove"
                kind: "danger"
                onClicked: {
                    if (removeButton.armed) {
                        Authix.remove(root.editing.name);
                        root.confirmRemove = "";
                        root.showList();
                    } else {
                        root.confirmRemove = root.editing.name;
                    }
                }
            }
            Item {
                Layout.fillWidth: true
            }
            Button {
                id: saveButton
                text: "save"
                kind: "primary"
                enabled: nameField.text.trim().length > 0 && Authix.busy === 0
                onClicked: {
                    const tags = tagsField.text.split(",").map(t => t.trim()).filter(t => t.length > 0);
                    Authix.edit(root.editing.name, nameField.text.trim(), tags);
                    root.showList();
                }
            }
        }
    }

    component AccountRow: Entry {
        id: row
        required property var modelData
        required property int index
        readonly property var code: Authix.codeFor(modelData.name)
        readonly property bool hotp: modelData.type === "hotp"
        readonly property bool copied: root.justCopied === modelData.name
        readonly property real frac: code && code.period ? Math.max(0, Math.min(1, code.remaining / code.period)) : 0
        // 0 → 1 over the last 8 seconds of a code, for a gradual shift to red.
        readonly property real urgency: !hotp && code !== null && code.remaining !== null ? Math.max(0, Math.min(1, (8 - code.remaining) / 7)) : 0
        readonly property color redder: Qt.rgba(Colors.red.r, Colors.red.g, Colors.red.b, urgency)
        key: index < 9 ? "alt " + (index + 1) : ""
        keySpace: true
        label: [modelData.issuer || modelData.name, modelData.account, ...(modelData.tags ?? []).map(t => "#" + t)].filter(x => x).join(" · ")
        selected: index === root.current
        onActivated: Authix.copy(modelData.name)
        RowLayout {
            spacing: 10
            Label {
                text: row.copied ? "copied" : row.code ? Authix.group(row.code.code) : row.hotp ? "generate" : ""
                mono: true
                font.pixelSize: row.code && !row.copied ? Theme.textLarge : Theme.textSmall
                font.weight: Font.DemiBold
                color: row.copied ? Colors.accent : row.code ? Qt.tint(Colors.ink, row.redder) : Colors.dim
                Behavior on color {
                    ColorAnimation {
                        duration: Motion.slow2
                    }
                }
            }
            // Countdown ring for TOTP codes.
            Shape {
                visible: !row.hotp
                implicitWidth: 18
                implicitHeight: 18
                preferredRendererType: Shape.CurveRenderer
                ShapePath {
                    strokeColor: Colors.alpha(Colors.ink, 0.15)
                    strokeWidth: 2.5
                    fillColor: "transparent"
                    PathAngleArc {
                        centerX: 9
                        centerY: 9
                        radiusX: 7
                        radiusY: 7
                        startAngle: 0
                        sweepAngle: 360
                    }
                }
                ShapePath {
                    strokeColor: Qt.tint(Colors.accent, row.redder)
                    strokeWidth: 2.5
                    capStyle: ShapePath.FlatCap
                    fillColor: "transparent"
                    PathAngleArc {
                        centerX: 9
                        centerY: 9
                        radiusX: 7
                        radiusY: 7
                        startAngle: -90
                        sweepAngle: 360 * ring.value
                    }
                }
                // Smooth between watch ticks; snap when a new period starts.
                QtObject {
                    id: ring
                    property real value: row.frac
                    Behavior on value {
                        enabled: ring.value > 1.5 / Math.max(1, row.code?.period ?? 30)
                        NumberAnimation {
                            duration: Motion.slow2
                        }
                    }
                }
            }
            Button {
                implicitWidth: 26
                implicitHeight: 26
                icon: "settings"
                onClicked: root.edit(row.modelData)
            }
        }
    }
}
