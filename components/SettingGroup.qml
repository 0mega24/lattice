import QtQuick
import QtQuick.Layouts
import qs.config
import qs.theme

// A heading and the rows of one group of data/settings.json, in the order of the file.
ColumnLayout {
    id: root
    required property string section
    required property string group
    // Hand-made rows of the group go after the schema rows.
    default property alias extra: extraRows.data

    Layout.fillWidth: true
    spacing: Theme.mini
    Label {
        Layout.fillWidth: true
        Layout.topMargin: Theme.gap
        Layout.leftMargin: Theme.gap + 2
        Layout.bottomMargin: Theme.mini
        text: root.group
        mono: true
        font.pixelSize: Theme.textHint
        color: Colors.faint
    }
    Repeater {
        model: Config.schema.filter(s => s.section === root.section && s.group === root.group)
        // A ColumnLayout, so the unused one of the two takes no height.
        ColumnLayout {
            required property var modelData
            // A hidden row takes no spacing either.
            visible: modelData.type === "list" || row.shown
            Layout.fillWidth: true
            spacing: Theme.mini
            Setting {
                id: row
                visible: spec.type !== "list" && shown
                spec: modelData
            }
            SettingList {
                visible: spec.type === "list"
                spec: modelData
            }
        }
    }
    ColumnLayout {
        id: extraRows
        Layout.fillWidth: true
        spacing: Theme.mini
    }
}
