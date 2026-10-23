// Bar.qml
// PanelWindow rendered once per monitor (instantiated by Variants in shell.qml).

import QtQuick
import QtQuick.Shapes
import Quickshell
import qs.workspaces
import qs.clock
import qs.volume
import qs.tray
import qs.system
import qs.notifications
import qs.media
import qs.controlcenter
import qs.window

PanelWindow {
    id: bar

    required property var modelData // injected by Variants — the ShellScreen

    screen: modelData

    // Toggled from Settings > Layout & Motion
    readonly property bool diagonal: Local.get("diagonalBar", true)

    anchors {
        top: true
        left: !diagonal
        right: !diagonal
    }

    // Diagonal cut on each end of the bar
    readonly property int cut: diagonal ? 28 : 0
    implicitWidth: diagonal ? Math.min(modelData.width * 0.7, 1600) : modelData.width
    implicitHeight: Theme.barHeight
    color: "transparent"
    exclusiveZone: implicitHeight

    // Background: full width on top, narrower at the bottom
    Shape {
        anchors.fill: parent
        preferredRendererType: Shape.CurveRenderer
        ShapePath {
            fillColor: Qt.alpha(Theme.bg, Theme.panelAlpha)
            strokeWidth: -1
            startX: 0
            startY: 0
            PathLine { x: bar.width; y: 0 }
            PathLine { x: bar.width - bar.cut; y: bar.height }
            PathLine { x: bar.cut; y: bar.height }
            PathLine { x: 0; y: 0 }
        }
        // Border follows the diagonals and the bottom edge
        ShapePath {
            fillColor: "transparent"
            strokeColor: Theme.border
            strokeWidth: 1
            joinStyle: ShapePath.RoundJoin
            startX: 0
            startY: bar.diagonal ? 0 : bar.height - 0.5
            PathLine { x: bar.cut; y: bar.height - 0.5 }
            PathLine { x: bar.width - bar.cut; y: bar.height - 0.5 }
            PathLine { x: bar.width; y: bar.diagonal ? 0 : bar.height - 0.5 }
        }
    }


    // Left section
    Workspaces {
        id: leftSection
        output: bar.screen.name
        anchors {
            left: parent.left
            verticalCenter: parent.verticalCenter
            leftMargin: 12 + bar.cut
        }
    }

    // Center section
    Clock {
        id: centerSection
        anchors.centerIn: parent
    }

    // Scratchpad indicators: T = terminal, S = music
    Scratchpads {
        output: bar.screen.name
        anchors {
            left: centerSection.right
            leftMargin: 14
            verticalCenter: parent.verticalCenter
        }
    }

    // Focused window title, filling whatever is left between the workspaces
    // and the centred clock. Anchored on both sides rather than given a
    // width: that gap is what bounds the elide, and it differs per monitor.
    ActiveWindow {
        anchors {
            left: leftSection.right
            right: centerSection.left
            verticalCenter: parent.verticalCenter
            leftMargin: 14
            rightMargin: 14
        }
    }

    // Right section. Flat layout: every widget has the same gap to its
    // neighbour. No groups, no separators.
    Row {
        id: rightSection
        anchors {
            right: parent.right
            verticalCenter: parent.verticalCenter
            rightMargin: 12 + bar.cut
        }
        spacing: 14

        // Five widgets (IdleInhibit, PowerProfile, Network, Bluetooth,
        // Wallpaper) moved into the Control Center to declutter the bar.
        // Their interactions live behind the CC tile grid; their state
        // is still surfaced via the same underlying services.
        Notifications  { anchors.verticalCenter: parent.verticalCenter }
        TrayCollapser  { anchors.verticalCenter: parent.verticalCenter }
        Media          { anchors.verticalCenter: parent.verticalCenter }
        Battery        { anchors.verticalCenter: parent.verticalCenter }
        Brightness     { anchors.verticalCenter: parent.verticalCenter }
        // Left of Volume deliberately: Microphone is intermittent, so the
        // always-present Volume icon would shift sideways if it sat after it.
        Microphone     { anchors.verticalCenter: parent.verticalCenter }
        Volume            { anchors.verticalCenter: parent.verticalCenter }
        CaffeineIndicator { anchors.verticalCenter: parent.verticalCenter }
        ControlCenter     { anchors.verticalCenter: parent.verticalCenter }
        Power             { anchors.verticalCenter: parent.verticalCenter }
    }
}
