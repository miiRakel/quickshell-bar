// LayoutMotionSection.qml
// Settings tab content for geometry (bar height, corner radii) and
// animation durations (animFast / animMed). Both are simple numeric
// sliders.

import QtQuick
import qs.settings.controls

Column {
    width: parent ? parent.width : 0
    spacing: 4

    SectionHeader { label: "GEOMETRY (px)" }
    NumberSlider {
        settingKey: "barHeight"
        label: "barHeight"
        minValue: 24; maxValue: 48; defaultValue: 32
        unitSuffix: "px"
    }
    NumberSlider {
        settingKey: "radius"
        label: "radius"
        minValue: 0; maxValue: 14; defaultValue: 6
        unitSuffix: "px"
    }
    NumberSlider {
        settingKey: "radiusSmall"
        label: "radiusSmall"
        minValue: 0; maxValue: 10; defaultValue: 4
        unitSuffix: "px"
    }

    SectionHeader { label: "SURFACE OPACITY (%)" }
    NumberSlider {
        settingKey: "panelOpacity"
        label: "panelOpacity"
        minValue: 30; maxValue: 100; defaultValue: 88
        unitSuffix: "%"
    }

    // Only stored here. An external theme sync reads it and turns the
    // wallpaper palette grey, for the shell and everything else it colours.
    SectionHeader { label: "COLOURS" }
    ToggleRow {
        settingKey: "monochrome"
        label: "monochrome"
        defaultValue: false
    }

    // One key, two switches: turning one on turns the other off.
    SectionHeader { label: "BAR STYLE" }
    ToggleRow {
        settingKey: "barStyle"
        label: "diagonal"
        defaultValue: "diagonal"
        onValue: "diagonal"
        offValue: "minimal"
    }
    ToggleRow {
        settingKey: "barStyle"
        label: "minimal"
        defaultValue: "diagonal"
        onValue: "minimal"
        offValue: "diagonal"
    }
    ToggleRow {
        settingKey: "minimalBlur"
        label: "minimalBlur"
        defaultValue: false
    }
    ToggleRow {
        settingKey: "hideBarOnLive"
        label: "hideBarOnLive"
        defaultValue: true
    }
    NumberSlider {
        settingKey: "minimalBarOpacity"
        label: "minimalOpacity"
        minValue: 0; maxValue: 100; defaultValue: 38
        unitSuffix: "%"
    }
    NumberSlider {
        settingKey: "minimalBarGrey"
        label: "minimalGrey"
        minValue: 0; maxValue: 60; defaultValue: 24
        unitSuffix: "%"
    }

    SectionHeader { label: "ANIMATION (ms)" }
    NumberSlider {
        settingKey: "animFast"
        label: "animFast"
        minValue: 0; maxValue: 300; defaultValue: 100
        unitSuffix: "ms"
    }
    NumberSlider {
        settingKey: "animMed"
        label: "animMed"
        minValue: 0; maxValue: 400; defaultValue: 140
        unitSuffix: "ms"
    }
}
