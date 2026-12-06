import QtQuick
import qs.config
import qs.theme
import qs.services

Item {
    id: root
    property real value: 0          // 0..1
    property string icon
    property bool muted: false
    property bool showValue: true
    property real step: 0.05
    readonly property alias pressed: area.pressed
    // With details, the right end (value and chevron) opens a settings page
    // instead of setting the level, so the slider can span the full width.
    property bool hasDetails: false
    readonly property real detailsWidth: 64
    signal moved(real value)
    signal iconClicked
    signal details
    implicitHeight: 40
    implicitWidth: 240
    property real shown: value
    Behavior on shown {
        enabled: !area.pressed
        Anim {
            duration: Motion.moderate1
            easing.bezierCurve: Motion.standard
        }
    }
    function set(v) {
        v = Math.max(0, Math.min(1, v));
        shown = v;
        moved(v);
    }
    Rectangle {
        id: track
        anchors.fill: parent
        radius: height / 2
        color: Colors.layer3
        clip: true
        Rectangle {
            width: Math.max(parent.height, parent.width * root.shown)
            height: parent.height
            radius: height / 2
            color: root.muted ? Colors.dim : Colors.accent
            Behavior on color {
                CAnim {}
            }
        }
    }
    MouseArea {
        id: area
        anchors.fill: parent
        cursorShape: Qt.PointingHandCursor
        preventStealing: true
        hoverEnabled: root.hasDetails
        property bool onIcon: false
        property bool onDetails: false
        readonly property bool hoverDetails: containsMouse && root.hasDetails && mouseX > width - root.detailsWidth
        onPressed: e => {
            onIcon = root.icon.length > 0 && e.x < root.height;
            onDetails = root.hasDetails && e.x > width - root.detailsWidth;
            if (!onIcon && !onDetails)
                root.set(e.x / width);
        }
        onPositionChanged: e => {
            if (pressed && !onIcon && !onDetails)
                root.set(e.x / width);
        }
        onClicked: {
            if (onIcon)
                root.iconClicked();
            else if (onDetails)
                root.details();
        }
        onWheel: e => root.set(root.value + (e.angleDelta.y > 0 ? root.step : -root.step))
    }
    Glyph {
        x: (root.height - width) / 2
        anchors.verticalCenter: parent.verticalCenter
        text: root.icon
        size: 18
        color: Colors.onAccent
    }
    Rectangle {
        visible: root.hasDetails
        anchors.right: parent.right
        anchors.verticalCenter: parent.verticalCenter
        anchors.rightMargin: 4
        width: root.detailsWidth - 4
        height: parent.height - 8
        radius: height / 2
        color: Colors.ink
        opacity: area.hoverDetails ? (area.pressed ? 0.16 : 0.08) : 0
        Behavior on opacity {
            NumberAnimation {
                duration: Motion.moderate1
            }
        }
    }
    Glyph {
        visible: root.hasDetails
        anchors.right: parent.right
        anchors.rightMargin: 12
        anchors.verticalCenter: parent.verticalCenter
        text: "󰅂"
        size: 16
        color: root.shown > 0.94 ? Colors.onAccent : Colors.dim
    }
    Label {
        visible: root.showValue
        anchors.right: parent.right
        anchors.rightMargin: root.hasDetails ? 32 : 14
        anchors.verticalCenter: parent.verticalCenter
        text: Math.round(root.shown * 100) + "%"
        font.pixelSize: Theme.textSmall
        font.weight: Font.DemiBold
        color: root.shown > 0.88 ? Colors.onAccent : Colors.dim
    }
}
