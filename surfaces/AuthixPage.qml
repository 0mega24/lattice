pragma ComponentBehavior: Bound
import QtQuick
import QtQuick.Controls
import QtQuick.Layouts
import QtQuick.Shapes
import qs.config
import qs.theme
import qs.services
import qs.components

// Authenticator: codes from the authix vault. Click a row to copy its code.
// Views: "list" (default), "add", "edit".
ColumnLayout {
    id: root
    width: 440
    spacing: 10
    property string view: "list"
    property var editing: null
    property string confirmRemove: ""
    property string justCopied: ""
    readonly property var shownAccounts: Authix.accounts.filter(a => Authix.matches(a, search.text))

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
            initPass.forceActiveFocus();
        else if (Authix.locked)
            unlockPass.forceActiveFocus();
        else if (view === "list")
            search.forceActiveFocus();
    }
    Connections {
        target: Authix
        function onLockedChanged() {
            root.view = "list";
            focusTimer.restart();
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

    PageHeader {
        Layout.fillWidth: true
        title: root.view === "add" ? "Add account" : root.view === "edit" ? "Edit account" : "Authenticator"
        IconButton {
            visible: root.view !== "list"
            icon: "arrow_back"
            tooltip: "Back"
            onClicked: {
                root.view = "list";
                focusTimer.restart();
            }
        }
        IconButton {
            visible: root.view === "list" && Authix.initialized && !Authix.locked
            icon: "screenshot_region"
            tooltip: "Scan a QR code on screen"
            onClicked: Authix.scan()
        }
        ActionButton {
            visible: root.view === "list" && Authix.initialized && !Authix.locked
            text: "Add"
            onClicked: root.view = "add"
        }
        IconButton {
            visible: Authix.initialized && !Authix.locked
            icon: "lock"
            tooltip: "Lock vault"
            onClicked: Authix.lock()
        }
    }

    // Status and errors. Never shows secrets: authix keeps them out of stderr.
    Label {
        Layout.fillWidth: true
        visible: text.length > 0
        text: Authix.error || Authix.message
        color: Authix.error ? Colors.red : Colors.dim
        wrapMode: Text.WordWrap
        font.pixelSize: Theme.textSmall
    }

    // Missing CLI.
    ColumnLayout {
        visible: !Authix.available
        Layout.fillWidth: true
        spacing: 6
        Label {
            Layout.fillWidth: true
            text: "Install authix (nix profile install ~/projects/authix#authix, or make install PREFIX=~/.local) and reopen this page."
            wrapMode: Text.WordWrap
            color: Colors.dim
        }
    }

    // First run: create the vault.
    ColumnLayout {
        visible: Authix.available && !Authix.initialized
        Layout.fillWidth: true
        spacing: 8
        Label {
            Layout.fillWidth: true
            text: "Create an encrypted vault. The passphrase cannot be recovered."
            wrapMode: Text.WordWrap
            color: Colors.dim
        }
        TextBox {
            id: initPass
            Layout.fillWidth: true
            icon: "key"
            placeholderText: "New passphrase"
            echoMode: TextInput.Password
            onAccepted: initConfirm.forceActiveFocus()
        }
        TextBox {
            id: initConfirm
            Layout.fillWidth: true
            icon: "key"
            placeholderText: "Repeat passphrase"
            echoMode: TextInput.Password
            onAccepted: createButton.clicked()
        }
        ActionButton {
            id: createButton
            Layout.alignment: Qt.AlignRight
            text: "Create vault"
            style: "filled"
            enabled: initPass.text.length > 0 && Authix.busy === 0
            onClicked: {
                if (initPass.text !== initConfirm.text) {
                    Authix.error = "Passphrases do not match";
                } else {
                    Authix.init(initPass.text);
                }
                initPass.clear();
                initConfirm.clear();
                initPass.forceActiveFocus();
            }
        }
    }

    // Locked.
    ColumnLayout {
        visible: Authix.available && Authix.initialized && Authix.locked
        Layout.fillWidth: true
        spacing: 8
        RowLayout {
            Layout.fillWidth: true
            spacing: 8
            TextBox {
                id: unlockPass
                Layout.fillWidth: true
                icon: "lock"
                placeholderText: "Vault passphrase"
                echoMode: TextInput.Password
                enabled: Authix.busy === 0
                onAccepted: {
                    if (text.length === 0)
                        return;
                    Authix.unlock(text, timeout.timeouts[timeout.currentIndex]);
                    clear();
                }
                onEnabledChanged: if (enabled && visible)
                    forceActiveFocus()
            }
            SelectField {
                id: timeout
                readonly property var timeouts: ["", "15m", "1h", "8h"]
                Layout.preferredWidth: 88
                implicitHeight: 44
                leftPadding: 12
                rightPadding: 12
                centered: true
                indicator: null
                model: ["Default", "15 min", "1 hour", "8 hours"]
            }
        }
    }

    // Unlocked: search and accounts.
    ColumnLayout {
        visible: Authix.available && Authix.initialized && !Authix.locked && root.view === "list"
        Layout.fillWidth: true
        spacing: 8
        TextBox {
            id: search
            Layout.fillWidth: true
            icon: "search"
            placeholderText: "Search " + Authix.accounts.length + " accounts"
            onTextChanged: list.currentIndex = 0
            Keys.onUpPressed: list.currentIndex = (list.currentIndex + list.count - 1) % Math.max(1, list.count)
            Keys.onDownPressed: list.currentIndex = (list.currentIndex + 1) % Math.max(1, list.count)
            onAccepted: {
                const a = root.shownAccounts[list.currentIndex];
                if (a)
                    Authix.copy(a.name);
            }
        }
        ListView {
            id: list
            Layout.fillWidth: true
            Layout.preferredHeight: Math.min(420, Math.max(52, contentHeight))
            clip: true
            spacing: 2
            model: root.shownAccounts
            boundsBehavior: Flickable.StopAtBounds
            highlightFollowsCurrentItem: false
            delegate: AccountRow {
                width: ListView.view.width
            }
            Label {
                anchors.centerIn: parent
                visible: parent.count === 0
                text: Authix.accounts.length === 0 ? "No accounts yet. Add one or scan a QR code." : "No matches"
                color: Colors.dim
            }
        }
        Label {
            Layout.fillWidth: true
            text: {
                const s = Authix.expiresIn;
                if (s < 0)
                    return "Unlocked with no timeout · Enter copies the selected code";
                const t = s >= 3600 ? Math.round(s / 3600) + " h" : s >= 60 ? Math.round(s / 60) + " min" : s + " s";
                return "Locks in " + t + " · Enter copies the selected code";
            }
            color: Colors.dim
            font.pixelSize: Theme.textSmall
        }
    }

    // Add account.
    ColumnLayout {
        visible: Authix.available && !Authix.locked && root.view === "add"
        Layout.fillWidth: true
        spacing: 8
        onVisibleChanged: if (visible)
            uriField.forceActiveFocus()
        RowLayout {
            Layout.fillWidth: true
            spacing: 8
            ActionButton {
                Layout.fillWidth: true
                icon: "screenshot_region"
                text: "Scan screen"
                onClicked: Authix.scan()
            }
            ActionButton {
                Layout.fillWidth: true
                icon: "content_copy"
                text: "From clipboard"
                onClicked: Authix.add("clipboard")
            }
        }
        Label {
            text: "Setup URI"
            color: Colors.dim
            font.pixelSize: Theme.textSmall
        }
        TextBox {
            id: uriField
            Layout.fillWidth: true
            icon: "key"
            placeholderText: "otpauth://…"
            echoMode: TextInput.Password
            onAccepted: {
                if (text.length === 0)
                    return;
                Authix.addUri(text);
                clear();
                root.view = "list";
            }
        }
        Label {
            text: "Or enter the setup key"
            color: Colors.dim
            font.pixelSize: Theme.textSmall
        }
        RowLayout {
            Layout.fillWidth: true
            spacing: 8
            TextBox {
                id: issuerField
                Layout.fillWidth: true
                placeholderText: "Issuer (GitHub)"
            }
            TextBox {
                id: accountField
                Layout.fillWidth: true
                placeholderText: "Account"
            }
        }
        TextBox {
            id: secretField
            Layout.fillWidth: true
            icon: "key"
            placeholderText: "Setup key (base32)"
            echoMode: TextInput.Password
            onAccepted: manualButton.clicked()
        }
        RowLayout {
            Layout.fillWidth: true
            spacing: 8
            SelectField {
                id: algoField
                Layout.fillWidth: true
                model: ["SHA1", "SHA256", "SHA512"]
            }
            SelectField {
                id: digitsField
                Layout.fillWidth: true
                model: ["6 digits", "7 digits", "8 digits"]
            }
            SelectField {
                id: periodField
                readonly property var periods: [30, 60, 15]
                Layout.fillWidth: true
                model: ["30 s", "60 s", "15 s"]
            }
        }
        ActionButton {
            id: manualButton
            Layout.alignment: Qt.AlignRight
            text: "Add"
            style: "filled"
            enabled: accountField.text.length > 0 && secretField.text.length > 0 && Authix.busy === 0
            onClicked: {
                Authix.addManual(issuerField.text.trim(), accountField.text.trim(), secretField.text, 6 + digitsField.currentIndex, periodField.periods[periodField.currentIndex], algoField.currentText);
                secretField.clear();
                issuerField.clear();
                accountField.clear();
                root.view = "list";
            }
        }
    }

    // Edit name and tags.
    ColumnLayout {
        visible: Authix.available && !Authix.locked && root.view === "edit" && root.editing !== null
        Layout.fillWidth: true
        spacing: 8
        onVisibleChanged: {
            if (!visible || !root.editing)
                return;
            nameField.text = root.editing.name;
            tagsField.text = (root.editing.tags ?? []).join(", ");
            nameField.forceActiveFocus();
        }
        Label {
            Layout.fillWidth: true
            text: [root.editing?.issuer, root.editing?.account].filter(x => x).join(" · ")
            color: Colors.dim
        }
        TextBox {
            id: nameField
            Layout.fillWidth: true
            placeholderText: "Name"
            onAccepted: saveButton.clicked()
        }
        TextBox {
            id: tagsField
            Layout.fillWidth: true
            placeholderText: "Tags, separated by commas"
            onAccepted: saveButton.clicked()
        }
        RowLayout {
            Layout.fillWidth: true
            ActionButton {
                icon: "delete"
                text: root.confirmRemove === root.editing?.name ? "Remove permanently" : "Remove"
                style: root.confirmRemove === root.editing?.name ? "filled" : "text"
                onClicked: {
                    if (root.confirmRemove === root.editing.name) {
                        Authix.remove(root.editing.name);
                        root.confirmRemove = "";
                        root.view = "list";
                    } else {
                        root.confirmRemove = root.editing.name;
                    }
                }
            }
            Item {
                Layout.fillWidth: true
            }
            ActionButton {
                id: saveButton
                text: "Save"
                style: "filled"
                enabled: nameField.text.trim().length > 0 && Authix.busy === 0
                onClicked: {
                    const tags = tagsField.text.split(",").map(t => t.trim()).filter(t => t.length > 0);
                    Authix.edit(root.editing.name, nameField.text.trim(), tags);
                    root.view = "list";
                }
            }
        }
    }

    component AccountRow: Rectangle {
        id: row
        required property var modelData
        required property int index
        readonly property var code: Authix.codeFor(modelData.name)
        readonly property bool hotp: modelData.type === "hotp"
        readonly property real frac: code && code.period ? Math.max(0, Math.min(1, code.remaining / code.period)) : 0
        // 0 → 1 over the last 8 seconds of a code, for a gradual shift to red.
        readonly property real urgency: !hotp && code !== null && code.remaining !== null ? Math.max(0, Math.min(1, (8 - code.remaining) / 7)) : 0
        readonly property color codeColor: Qt.tint(Colors.ink, Qt.rgba(Colors.red.r, Colors.red.g, Colors.red.b, urgency))
        readonly property color ringColor: Qt.tint(Colors.accent, Qt.rgba(Colors.red.r, Colors.red.g, Colors.red.b, urgency))
        implicitHeight: 58
        radius: height / 2
        color: index === list.currentIndex ? Colors.layer3 : "transparent"
        StateLayer {
            id: layer
            onClicked: Authix.copy(row.modelData.name)
        }
        RowLayout {
            anchors.fill: parent
            anchors.leftMargin: 16
            anchors.rightMargin: 8
            spacing: 12
            ColumnLayout {
                Layout.fillWidth: true
                spacing: 1
                Label {
                    Layout.fillWidth: true
                    text: row.modelData.issuer || row.modelData.name
                    font.weight: Font.DemiBold
                    elide: Text.ElideRight
                }
                Label {
                    Layout.fillWidth: true
                    text: [row.modelData.account, ...(row.modelData.tags ?? []).map(t => "#" + t)].filter(x => x).join("  ")
                    color: Colors.dim
                    font.pixelSize: Theme.textSmall
                    elide: Text.ElideRight
                }
            }
            Label {
                text: root.justCopied === row.modelData.name ? "Copied" : row.code ? Authix.group(row.code.code) : row.hotp ? "Generate" : ""
                font.family: row.code && root.justCopied !== row.modelData.name ? Theme.mono : Theme.sans
                font.pixelSize: row.code && root.justCopied !== row.modelData.name ? 20 : Theme.textBody
                font.weight: Font.DemiBold
                color: root.justCopied === row.modelData.name ? Colors.accent : row.code ? row.codeColor : Colors.dim
                Behavior on color {
                    ColorAnimation {
                        duration: 1000
                    }
                }
            }
            // Countdown ring for TOTP codes.
            Item {
                visible: !row.hotp
                implicitWidth: 22
                implicitHeight: 22
                Shape {
                    anchors.fill: parent
                    layer.enabled: true
                    layer.samples: 4
                    ShapePath {
                        // Visible on both the plain and the selected row.
                        strokeColor: Qt.alpha(Colors.ink, 0.15)
                        strokeWidth: 3
                        fillColor: "transparent"
                        PathAngleArc {
                            centerX: 11
                            centerY: 11
                            radiusX: 8
                            radiusY: 8
                            startAngle: 0
                            sweepAngle: 360
                        }
                    }
                    ShapePath {
                        strokeColor: row.ringColor
                        strokeWidth: 3
                        capStyle: ShapePath.FlatCap
                        Behavior on strokeColor {
                            ColorAnimation {
                                duration: 1000
                            }
                        }
                        fillColor: "transparent"
                        PathAngleArc {
                            centerX: 11
                            centerY: 11
                            radiusX: 8
                            radiusY: 8
                            startAngle: -90
                            sweepAngle: 360 * ring.value
                        }
                    }
                }
                // Smooth between watch ticks; snap when a new period starts.
                QtObject {
                    id: ring
                    property real value: row.frac
                    Behavior on value {
                        enabled: ring.value > 1.5 / Math.max(1, row.code?.period ?? 30)
                        NumberAnimation {
                            duration: 1000
                        }
                    }
                }
            }
            IconButton {
                implicitWidth: 30
                implicitHeight: 30
                icon: "settings"
                iconSize: 15
                opacity: layer.containsMouse || hovered ? 1 : 0.4
                onClicked: {
                    root.editing = row.modelData;
                    root.confirmRemove = "";
                    root.view = "edit";
                }
            }
        }
    }
}
