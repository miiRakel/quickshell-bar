// SysStats.qml
// Read-only text readout of CPU clock, memory and swap.

import QtQuick
import qs

Row {
    id: root
    spacing: 10

    Component.onCompleted: SysStatsService.users++
    Component.onDestruction: SysStatsService.users--

    Repeater {
        model: [
            SysStatsService.cpuMhz + " MHz",
            "RAM " + SysStatsService.memPercent + "%",
            "SWAP " + SysStatsService.swapPercent + "%"
        ]
        delegate: Text {
            required property string modelData
            anchors.verticalCenter: parent ? parent.verticalCenter : undefined
            text: modelData
            color: Theme.text
            opacity: 0.8
            font.family: Theme.fontMono
            font.pixelSize: Theme.fontSizeSmall
        }
    }
}
