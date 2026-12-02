// Scratchpads.qml
// T / S chips for the terminal and music scratchpads (Hyprland special
// workspaces). A chip lights up while its scratchpad is open on this monitor.

import QtQuick
import Quickshell.Hyprland
import qs

Row {
    id: root

    required property string output   // monitor name, e.g. "HDMI-A-1"

    // Special workspace open on THIS monitor ("" = none), e.g. "special:music"
    property string activeSpecial: ""

    spacing: 4

    Connections {
        target: Hyprland
        function onRawEvent(event) {
            if (event === null || event === undefined || event.name !== "activespecial") return;
            // Payload: "<workspace name>,<monitor>"; empty name = closed
            const d = event.data || "";
            const comma = d.lastIndexOf(",");
            if (comma < 0) return;
            if (d.substring(comma + 1) !== root.output) return;
            root.activeSpecial = d.substring(0, comma);
        }
    }

    Repeater {
        model: [
            { key: "terminal", label: "T" },
            { key: "music",    label: "S" }
        ]
        delegate: MouseArea {
            id: chip
            required property var modelData
            readonly property bool lit: root.activeSpecial === "special:" + modelData.key

            implicitWidth: 22
            implicitHeight: 22
            hoverEnabled: true
            cursorShape: Qt.PointingHandCursor
            onClicked: Hyprland.dispatch('hl.dsp.workspace.toggle_special("' + modelData.key + '")')

            Rectangle {
                anchors.fill: parent
                radius: Theme.radiusSmall
                color: chip.lit ? Theme.accent : (chip.containsMouse ? Theme.surface : "transparent")
                Behavior on color { ColorAnimation { duration: Theme.animMed } }
            }
            Text {
                anchors.centerIn: parent
                text: chip.modelData.label
                color: chip.lit ? Theme.accentText : Theme.text
                opacity: chip.lit ? 1.0 : 0.55
                font.family: Theme.fontMono
                font.pixelSize: Theme.fontSizeNormal
                font.weight: chip.lit ? Font.Bold : Font.Medium
                Behavior on color   { ColorAnimation  { duration: Theme.animMed } }
                Behavior on opacity { NumberAnimation { duration: Theme.animMed } }
            }
        }
    }
}
