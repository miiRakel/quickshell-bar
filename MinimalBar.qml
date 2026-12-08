// MinimalBar.qml
// The "minimal" bar style: a floating, rounded, translucent strip. Bar.qml
// is the "diagonal" style; Settings > Layout picks one (key barStyle).
// Colours come from Theme, so it follows the wallpaper like the other one.

import QtQuick
import Quickshell
import Quickshell.Wayland
import qs.workspaces
import qs.clock
import qs.volume
import qs.tray
import qs.system
import qs.notifications
import qs.media
import qs.controlcenter
import qs.launcher

PanelWindow {
    id: bar

    required property var modelData // injected by Variants — the ShellScreen

    screen: modelData

    // The namespace decides whether the compositor blurs behind the bar, and it
    // is fixed once the window exists. shell.qml therefore creates a new bar
    // when the minimalBlur setting changes.
    property bool frosted: false
    WlrLayershell.namespace: frosted ? "quickshell-minimal-glass" : "quickshell-minimal"

    // Top edge only, so the compositor centres it.
    anchors {
        top: true
    }
    margins {
        top: 6
    }

    // Same width as the diagonal bar.
    implicitWidth: Math.min(modelData.width * 0.7, 1600)
    implicitHeight: 30
    color: "transparent"
    exclusiveZone: implicitHeight

    // Frosted grey: the theme background pulled toward its text colour, so it
    // still follows the wallpaper, and thin enough for the blur to show.
    readonly property color glass:
        Qt.tint(Theme.bg, Qt.alpha(Theme.text, Local.get("minimalBarGrey", 24) / 100))

    // At 0 % nothing may be left behind, so the edge and the sheen fade out
    // with the fill.
    readonly property real fill: Local.get("minimalBarOpacity", 38) / 100
    readonly property real edgeStrength: Math.min(1, fill / 0.38)

    Rectangle {
        anchors.fill: parent
        radius: 10
        color: Qt.alpha(bar.glass, bar.fill)
        border.color: Qt.alpha(Theme.text, 0.22 * bar.edgeStrength)
        border.width: 1

        // Sheen along the top, which is most of what reads as glass.
        Rectangle {
            anchors.fill: parent
            anchors.margins: 1
            radius: parent.radius - 1
            gradient: Gradient {
                GradientStop { position: 0.0; color: Qt.alpha(Theme.text, 0.14 * bar.edgeStrength) }
                GradientStop { position: 0.55; color: Qt.alpha(Theme.text, 0.02 * bar.edgeStrength) }
                GradientStop { position: 1.0; color: "transparent" }
            }
        }
    }

    // Left: launcher, workspaces, system readout
    Row {
        id: leftSection
        anchors {
            left: parent.left
            leftMargin: 8
            verticalCenter: parent.verticalCenter
        }
        spacing: 14

        MouseArea {
            width: 22
            height: 22
            anchors.verticalCenter: parent.verticalCenter
            hoverEnabled: true
            cursorShape: Qt.PointingHandCursor
            onClicked: LauncherService.togglePopup()

            Rectangle {
                anchors.fill: parent
                radius: Theme.radiusSmall
                color: parent.containsMouse ? Theme.surface : "transparent"
            }
            // Font Awesome 7 Solid:  grid of four
            BarIcon {
                anchors.centerIn: parent
                glyph: ""
            }
        }

        Workspaces {
            output: bar.screen.name
            minimal: true
            anchors.verticalCenter: parent.verticalCenter
        }
        Scratchpads {
            output: bar.screen.name
            anchors.verticalCenter: parent.verticalCenter
        }
        SysStats { anchors.verticalCenter: parent.verticalCenter }
    }

    // Center
    Clock {
        compact: true
        anchors.centerIn: parent
    }

    // Right
    Row {
        id: rightSection
        anchors {
            right: parent.right
            rightMargin: 8
            verticalCenter: parent.verticalCenter
        }
        spacing: 12

        Media             { spotifyTitle: true; anchors.verticalCenter: parent.verticalCenter }
        TrayCollapser     { anchors.verticalCenter: parent.verticalCenter }
        CaffeineIndicator { anchors.verticalCenter: parent.verticalCenter }
        Battery           { anchors.verticalCenter: parent.verticalCenter }
        Brightness        { anchors.verticalCenter: parent.verticalCenter }
        Microphone        { anchors.verticalCenter: parent.verticalCenter }
        Volume            { anchors.verticalCenter: parent.verticalCenter }
        Notifications     { anchors.verticalCenter: parent.verticalCenter }
        ControlCenter     { anchors.verticalCenter: parent.verticalCenter }
        Power             { anchors.verticalCenter: parent.verticalCenter }
    }
}
