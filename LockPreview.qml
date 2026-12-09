// LockPreview.qml
// Design preview of the lock screen. It is an ordinary overlay, NOT a session
// lock: nothing is locked and nothing typed is stored or checked.
//
//   qs -p ~/src/quickshell-bar/LockPreview.qml
//
// Click = finger accepted, type + Enter = password accepted, right click =
// rejected, Esc = close. Closes by itself after a minute.

import QtQuick
import Quickshell
import Quickshell.Io
import Quickshell.Wayland
import qs
import qs.lock

ShellRoot {
    PanelWindow {
        id: window

        anchors { top: true; bottom: true; left: true; right: true }
        exclusionMode: ExclusionMode.Ignore
        WlrLayershell.layer: WlrLayer.Overlay
        WlrLayershell.keyboardFocus: WlrKeyboardFocus.Exclusive
        WlrLayershell.namespace: "quickshell-lockpreview"
        color: "black"

        FileView {
            id: wall
            path: Quickshell.env("HOME") + "/.cache/skwd-wall-v2/last-wallpaper.json"
            blockLoading: true
        }

        LockFace {
            id: face
            anchors.fill: parent
            userName: Quickshell.env("USER")
            wallpaperSource: {
                try { return "file://" + JSON.parse(wall.text()).path; } catch (e) { return ""; }
            }
        }

        function accept(by) {
            if (face.result === "verified") return;
            face.method = by;
            face.result = "verified";
            exitTimer.start();
        }
        function reject() {
            if (face.result === "verified") return;
            face.result = "failed";
            retryTimer.restart();
        }

        Timer { id: exitTimer; interval: 650; onTriggered: { face.leaving = true; quitTimer.start(); } }
        Timer { id: quitTimer; interval: 700; onTriggered: Qt.quit() }
        Timer { id: retryTimer; interval: 1500; onTriggered: face.result = "waiting" }
        Timer { interval: 1000; running: true; repeat: true; onTriggered: face.now = new Date() }
        Timer { interval: 60000; running: true; onTriggered: Qt.quit() }

        Item {
            anchors.fill: parent
            focus: true
            Keys.onPressed: event => {
                event.accepted = true;
                if (event.key === Qt.Key_Escape) {
                    Qt.quit();
                } else if (event.key === Qt.Key_Return || event.key === Qt.Key_Enter) {
                    if (face.typed > 0) window.accept("Password");
                } else if (event.key === Qt.Key_Backspace) {
                    face.typed = Math.max(0, face.typed - 1);
                } else if (event.text.length > 0 && !event.isAutoRepeat) {
                    face.typed += 1;
                }
            }

            MouseArea {
                anchors.fill: parent
                acceptedButtons: Qt.LeftButton | Qt.RightButton
                onClicked: mouse => {
                    if (mouse.button === Qt.RightButton) window.reject();
                    else window.accept("Finger");
                }
            }
        }
    }
}
