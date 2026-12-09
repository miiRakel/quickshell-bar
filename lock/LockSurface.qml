// LockSurface.qml
// Per-screen lock UI: LockFace for the look, plus the invisible password field
// and the mouse handling. Quickshell instantiates one per ShellScreen via the
// `surface: Component { LockSurface { } }` in Lock.qml. All state is in
// LockService, so every screen shows the same thing.

import QtQuick
import Quickshell
import Quickshell.Wayland
import qs
import qs.lock
import qs.wallpaper
import Quickshell.Io

WlSessionLockSurface {
    id: surface

    // Solid-black fallback for the brief moment before the Image actually
    // lays out — guards against transparent flicker (per Quickshell docs:
    // transparent WlSessionLockSurface backgrounds are buggy).
    color: "black"

    // Live ticking clock.
    //
    // We deliberately use a plain Timer + `new Date()` instead of
    // Quickshell's SystemClock here. SystemClock's internal timer is
    // monotonic-clock based and doesn't recover cleanly from system
    // suspend: with `precision: Minutes`, the displayed `date` property
    // gets stuck at the pre-suspend value and only refreshes when the
    // surface is rebuilt (i.e. via lock-unlock-relock). On a lock screen
    // this is exactly the wrong place to have a stale clock.
    //
    // `new Date()` always reads the system clock fresh, so the next 1 s
    // tick after wake repaints with the correct time. The 1 s cadence
    // costs nothing visually because Text bindings only re-render when
    // the formatted string actually changes (i.e. once per minute).
    // See gotcha #64 in docs/QUICKSHELL_REFERENCE.md.
    property var now: new Date()
    Timer {
        interval: 1000
        running: true
        repeat: true
        onTriggered: surface.now = new Date()
    }

    LockFace {
        anchors.fill: parent
        // LockService keeps the wallpaper from before the screens went away.
        wallpaperSource: LockService.wallpaperPath !== "" ? "file://" + LockService.wallpaperPath
            : WallpaperService.pathFor(surface.screen ? surface.screen.name : "")
        userName: Quickshell.env("USER")
        now: surface.now
        typed: LockService.buffer.length
        attention: LockService.awake
        result: LockService.result
        method: LockService.method
        leaving: LockService.leaving
        introSerial: LockService.introSerial
        waitingText: LockService.pamChecking ? "Verifying password"
            : LockService.fingerListening ? "Finger verifying · Password ready"
            : "Password ready"
        failedText: LockService.pamError.length > 0 ? LockService.pamError : "Try again"
    }

    // Mouse: any real movement brings up the field. The pointer is hidden.
    MouseArea {
        id: pointer
        anchors.fill: parent
        hoverEnabled: true
        cursorShape: Qt.BlankCursor
        // The first position is where the pointer already was at lock time.
        property real lastX: -1
        property real lastY: -1
        onPositionChanged: mouse => {
            if (pointer.lastX >= 0
                    && Math.abs(mouse.x - pointer.lastX) + Math.abs(mouse.y - pointer.lastY) < 12)
                return;
            if (pointer.lastX >= 0) LockService.pointerMoved();
            pointer.lastX = mouse.x;
            pointer.lastY = mouse.y;
        }
        onClicked: { passField.forceActiveFocus(); LockService.poke(); }
    }

    // The password field is never drawn; LockFace shows one mark per character.
    // A TextInput rather than raw key events, so dead keys and compose work.
    TextInput {
        id: passField
        width: 1
        height: 1
        opacity: 0
        echoMode: TextInput.Password
        // Blocked while the screens are dark: keystrokes then are a wake
        // gesture aimed at a black screen, and key repeat turns one of them
        // into dozens.
        readOnly: LockService.pamChecking || LockService.inputBlocked
                  || LockService.result === "verified"
        Component.onCompleted: {
            text = LockService.buffer;
            forceActiveFocus();
        }
        onTextEdited: LockService.buffer = text

        Keys.onPressed: event => {
            // A password is typed, never held. Dropping auto-repeat means a
            // key held down -- to wake a dark screen, say -- adds at most one
            // character instead of 30 a second.
            if (event.isAutoRepeat || LockService.inputBlocked) {
                event.accepted = true;
                return;
            }
            if (event.key === Qt.Key_Escape) {
                LockService.dismiss();
                event.accepted = true;
                return;
            }
            LockService.poke();
            if (event.key === Qt.Key_Return || event.key === Qt.Key_Enter) {
                LockService.submit();
                event.accepted = true;
            }
        }
    }

    // ---- Lifecycle wiring ----
    Connections {
        target: LockService

        // Keep every screen's field equal to the shared buffer, so it does not
        // matter which one has the keyboard.
        function onBufferChanged() {
            if (passField.text !== LockService.buffer) passField.text = LockService.buffer;
        }

        // Refocus on lock open and when the screens come back.
        function onLockedChanged() {
            if (LockService.locked) Qt.callLater(() => passField.forceActiveFocus());
        }
        function onInputBlockedChanged() {
            if (!LockService.inputBlocked) Qt.callLater(() => passField.forceActiveFocus());
        }
        function onPamCheckingChanged() {
            if (!LockService.pamChecking) Qt.callLater(() => passField.forceActiveFocus());
        }
    }
}
