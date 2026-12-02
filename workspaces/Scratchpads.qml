// Scratchpads.qml
// T / S chips for the terminal and music scratchpads. A chip lights up while
// its scratchpad is open on this monitor. Goes through Compositor, so it
// shows nothing on compositors without scratchpads.

import QtQuick
import qs
import qs.compositor

Row {
    id: root

    required property string output   // monitor name, e.g. "HDMI-A-1"

    // Scratchpad open on THIS monitor ("" = none), e.g. "music"
    readonly property string active: Compositor.activeScratchpads[root.output] || ""

    visible: Compositor.supportsScratchpads
    spacing: 4

    Repeater {
        model: [
            { key: "terminal", label: "T" },
            { key: "music",    label: "S" }
        ]
        delegate: MouseArea {
            id: chip
            required property var modelData
            readonly property bool lit: root.active === modelData.key

            implicitWidth: 22
            implicitHeight: 22
            hoverEnabled: true
            cursorShape: Qt.PointingHandCursor
            onClicked: Compositor.dispatchScratchpad(modelData.key)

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
