// LockFace.qml
// The look of the lock screen, with no locking or authentication in it.
// It only draws what it is told: LockSurface.qml drives it from LockService,
// LockPreview.qml from clicks and keys.

import QtQuick
import QtQuick.Effects
import qs

Item {
    id: face

    property string wallpaperSource: ""
    property string userName: ""
    property var now: new Date()
    property int typed: 0
    property bool attention: false       // show the square without typing
    property string result: "waiting"    // waiting | verified | failed
    property string method: ""           // "Finger" or "Password"
    property bool leaving: false         // run the exit animation
    property int introSerial: 0          // change to draw the frame again
    property string waitingText: "Finger verifying · Password ready"
    property string failedText: "Try again"

    // The diamond turns into a square once there is something to show in it.
    readonly property bool engaged: typed > 0 || attention || result !== "waiting"

    onResultChanged: if (result === "failed") shake.restart()
    onIntroSerialChanged: introAnim.restart()
    onLeavingChanged: {
        if (leaving) {
            leave.restart();
        } else {
            leave.stop();
            exit = 0;
        }
    }

    // ---- Timing ----

    property real intro: 0      // 0..1, lines being drawn
    property real exit: 0       // 0..1, frame flying out
    property real shakeX: 0

    NumberAnimation {
        id: introAnim
        target: face; property: "intro"
        from: 0; to: 1
        duration: 900
        easing.type: Easing.InOutCubic
    }
    Component.onCompleted: introAnim.start()

    NumberAnimation {
        id: leave
        target: face; property: "exit"
        from: 0; to: 1
        duration: 620
        easing.type: Easing.InCubic
    }

    SequentialAnimation {
        id: shake
        NumberAnimation { target: face; property: "shakeX"; to: 18;  duration: 50 }
        NumberAnimation { target: face; property: "shakeX"; to: -14; duration: 70 }
        NumberAnimation { target: face; property: "shakeX"; to: 8;   duration: 70 }
        NumberAnimation { target: face; property: "shakeX"; to: 0;   duration: 60 }
    }

    // ---- Colours: follow the shell theme, so monochrome works by itself ----

    readonly property bool mono: Local.get("monochrome", false) === true
    readonly property color line: face.result === "failed" ? Theme.errorBright : Theme.accent
    readonly property color minuteColor: face.mono ? Theme.textDim : Theme.accent

    // All sizes follow the screen height, so both monitors look the same.
    readonly property real side: face.height * 0.5

    // ---- Background ----

    Rectangle { anchors.fill: parent; color: Theme.bg }

    Image {
        anchors.fill: parent
        source: face.wallpaperSource
        fillMode: Image.PreserveAspectCrop
        asynchronous: true
        sourceSize.width: face.width
        sourceSize.height: face.height
    }

    // Darker once the square is up, so the small text stays readable.
    Rectangle {
        anchors.fill: parent
        color: "#000000"
        opacity: face.engaged ? 0.42 : 0.18
        Behavior on opacity { NumberAnimation { duration: 320 } }
    }

    // ---- Frames ----

    // A square outline whose four edges grow clockwise from their corners.
    component Outline: Item {
        id: outline
        property real size
        property real weight: 2
        property color tint
        property real drawn: 1
        width: size
        height: size

        Rectangle {
            width: outline.size * outline.drawn; height: outline.weight
            color: outline.tint; antialiasing: true
        }
        Rectangle {
            x: outline.size - outline.weight
            width: outline.weight; height: outline.size * outline.drawn
            color: outline.tint; antialiasing: true
        }
        Rectangle {
            x: outline.size * (1 - outline.drawn); y: outline.size - outline.weight
            width: outline.size * outline.drawn; height: outline.weight
            color: outline.tint; antialiasing: true
        }
        Rectangle {
            y: outline.size * (1 - outline.drawn)
            width: outline.weight; height: outline.size * outline.drawn
            color: outline.tint; antialiasing: true
        }
    }

    component Gem: Rectangle {
        property real size: 10
        width: size
        height: size
        rotation: 45
        antialiasing: true
    }

    // Inner frame.
    Outline {
        id: inner
        anchors.centerIn: parent
        anchors.horizontalCenterOffset: face.shakeX
        size: face.side
        tint: face.line
        drawn: face.intro
        opacity: (1 - face.exit) * 0.95
        scale: 1 + face.exit * 1.3

        property real angle: face.engaged ? 0 : 45
        Behavior on angle {
            NumberAnimation { duration: 520; easing.type: Easing.OutBack; easing.overshoot: 0.9 }
        }
        rotation: angle + face.exit * 8
    }

    // Outer frame: fainter and slower, so the two separate while turning.
    Item {
        id: outer
        anchors.centerIn: parent
        anchors.horizontalCenterOffset: face.shakeX
        width: face.side + face.side * 0.07
        height: width
        opacity: 1 - face.exit
        scale: 1 + face.exit * 1.7

        property real angle: face.engaged ? 0 : 45
        Behavior on angle {
            NumberAnimation { duration: 780; easing.type: Easing.OutBack; easing.overshoot: 0.7 }
        }
        rotation: angle + face.exit * 13

        Outline {
            size: outer.width
            weight: 1
            tint: face.line
            drawn: Math.max(0, face.intro * 1.3 - 0.3)
            opacity: 0.38
        }

        Repeater {
            model: 4
            Gem {
                required property int index
                size: Math.max(7, face.side * 0.013)
                color: face.line
                // Upright diamonds whatever the frame is doing.
                rotation: 45 - outer.rotation
                x: (index === 1 || index === 2 ? outer.width : 0) - width / 2
                y: (index >= 2 ? outer.height : 0) - height / 2
                opacity: face.intro
            }
        }
    }

    // ---- Clock: hours above minutes, stepped to the side ----

    Item {
        id: clock
        anchors.centerIn: parent
        width: face.height * 0.44
        height: face.height * 0.40

        // Held back until the lines are mostly drawn.
        readonly property real shown: face.engaged ? 0 : Math.max(0, face.intro * 2 - 1)
        property real visibleness: shown
        Behavior on visibleness { NumberAnimation { duration: 260 } }

        opacity: visibleness
        visible: opacity > 0

        layer.enabled: true
        layer.effect: MultiEffect {
            blurEnabled: true
            blur: 1 - clock.visibleness
            blurMax: 32
            shadowEnabled: true
            shadowColor: "#000000"
            shadowOpacity: 0.35
            shadowBlur: 1.0
            shadowVerticalOffset: 3
        }

        Text {
            anchors.centerIn: parent
            anchors.horizontalCenterOffset: -face.height * 0.032
            anchors.verticalCenterOffset: -face.height * 0.068
            text: Qt.formatDateTime(face.now, "HH")
            color: Theme.text
            font.family: "Inter"
            font.weight: Font.Bold
            font.pixelSize: face.height * 0.15
        }
        Text {
            anchors.centerIn: parent
            anchors.horizontalCenterOffset: face.height * 0.040
            anchors.verticalCenterOffset: face.height * 0.068
            text: Qt.formatDateTime(face.now, "mm")
            color: face.minuteColor
            font.family: "Inter"
            font.weight: Font.Bold
            font.pixelSize: face.height * 0.15
        }
    }

    // ---- Inside the square: name, password, indicator, status ----

    Item {
        id: entry
        anchors.centerIn: parent
        anchors.horizontalCenterOffset: face.shakeX
        width: face.side
        height: face.side

        property real visibleness: face.engaged ? 1 : 0
        Behavior on visibleness { NumberAnimation { duration: 320 } }

        opacity: visibleness * (1 - face.exit)
        visible: opacity > 0

        component Label: Text {
            anchors.horizontalCenter: parent.horizontalCenter
            font.family: "Inter"
            font.weight: Font.DemiBold
            font.capitalization: Font.AllUppercase
            font.letterSpacing: face.height * 0.003
            style: Text.Raised
            styleColor: "#80000000"
        }

        Label {
            y: parent.height * 0.34
            text: face.userName
            color: Theme.text
            font.pixelSize: face.height * 0.019
        }

        Label {
            y: parent.height * 0.44
            visible: face.typed === 0
            text: "Password"
            color: Theme.textDim
            font.pixelSize: face.height * 0.014
        }

        Row {
            anchors.horizontalCenter: parent.horizontalCenter
            y: parent.height * 0.445
            spacing: face.height * 0.006
            Repeater {
                model: Math.min(face.typed, 24)
                Gem { size: face.height * 0.0065; color: Theme.text }
            }
        }

        Rectangle {
            anchors.horizontalCenter: parent.horizontalCenter
            y: parent.height * 0.50
            width: parent.width * 0.40
            height: 1
            color: face.line
            opacity: 0.7
        }

        // Indicator: an empty diamond that fills when verified.
        Item {
            id: mark
            anchors.horizontalCenter: parent.horizontalCenter
            y: parent.height * 0.70
            width: face.height * 0.032
            height: width

            Gem {
                anchors.centerIn: parent
                size: mark.width
                color: "transparent"
                border.width: 1.5
                border.color: face.line
            }
            Gem {
                anchors.centerIn: parent
                size: mark.width
                color: face.line
                scale: face.result === "verified" ? 1 : 0
                Behavior on scale { NumberAnimation { duration: 240; easing.type: Easing.OutBack } }
            }
            Repeater {
                model: 2
                Gem {
                    required property int index
                    size: face.height * 0.0045
                    color: face.line
                    x: index === 0 ? -mark.width * 0.55 : mark.width * 1.55 - width
                    y: (mark.height - height) / 2
                }
            }
        }

        Label {
            y: parent.height * 0.82
            text: face.result === "verified" ? face.method + " verified"
                : face.result === "failed" ? face.failedText
                : face.waitingText
            color: face.line
            font.pixelSize: face.height * 0.013
        }
    }
}
