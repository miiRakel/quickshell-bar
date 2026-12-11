pragma Singleton

// LockService.qml
// Session-lock state + PAM. Drives the WlSessionLock instance defined in
// lock/Lock.qml.
//
// Two callers:
//   - qs.system's IdleService, on its idle-lock stage. Calls lock() directly.
//   - the qs-IPC handler in shell.qml, for a compositor keybind like
//     Mod+Shift+X and for the lock-on-suspend systemd unit.
//
// Lifecycle:
//   1. lock()              → locked=true; pam.active=true; surface UIs appear
//   2. respond(text)       → pam.respond if responseRequired (called from
//                            password TextInput on Enter)
//   3. PAM completes:
//        Success → locked=false (unlock); pamError cleared
//        Failed  → pamError="Authentication failed"; pam restarted for retry
//
// Multi-monitor: the PamContexts and the whole state of the lock face live
// here, so every WlSessionLockSurface shows the same thing.
//
// Two ways in, running side by side: the password (pam) and the fingerprint
// reader (finger). Either one succeeding calls succeed().
//
// Wallpaper: the lock surfaces read their blurred background directly from
// WallpaperService now (per-monitor, via WallpaperService.pathFor(screen.name)).
// This module previously parsed ~/.config/waypaper/config.ini for that path,
// but waypaper has been replaced by the in-shell wallpaper module.

import QtQuick
import Quickshell
import Quickshell.Io
import Quickshell.Services.Pam
import qs
import qs.compositor
import qs.wallpaper

Singleton {
    id: root

    // ---- Public state ----

    // Drives WlSessionLock.locked. Stays true until PAM completes Success.
    property bool locked: false

    // Latest message from PAM (e.g. "Password:"). Surface UIs may show it.
    property string pamMessage: ""

    // Set to a human-readable string after a failed auth attempt; bound to
    // password-field error styling. Persists across the auto-restarted PAM
    // session so the user actually sees it; cleared only on the next user
    // attempt (in respond()) or on success.
    property string pamError: ""

    // True while PAM is mid-conversation (used to gate respond() calls).
    property bool pamActive: false

    // Mirrors WlSessionLock.secure — true once the compositor confirms every
    // output is covered by a lock surface. Written imperatively from
    // lock/Lock.qml, which owns the WlSessionLock instance; nothing binds it,
    // so the assignment is safe (gotcha #68).
    //
    // SleepService gates on this: it holds a logind delay inhibitor open
    // until the lock is genuinely on screen, so the machine can't suspend
    // with the desktop still visible.
    property bool secure: false

    // True between respond() and the PAM completion signal — i.e. while
    // pam_unix is performing its ~2 s validation. Drives the disabled +
    // dimmed state of the password field, so the user can see their input
    // was received and that they should wait.
    property bool pamChecking: false

    // Whether the monitors are currently off because the idle cycle blanked
    // them. Bound from shell.qml rather than read directly: qs.system
    // already imports qs.lock (IdleService calls lock()), so importing
    // qs.system from here would close a module cycle.
    property bool screensBlanked: false

    // Input that arrives while the screens are dark is blind — the user
    // cannot see the field, so it is a wake gesture, not a password. With
    // key repeat at 30/s a single held key injects roughly 30 characters,
    // which is how the password field ended up pre-filled after every idle
    // blank.
    //
    // Derived, never assigned. A pushed flag that missed its clearing edge
    // would leave the field permanently unable to accept a password, and
    // ext-session-lock keeps the screen locked when its client dies, so
    // recovery from that is a TTY. As a pure function of screensBlanked and
    // a self-terminating timer there is no stored state to get stuck: if
    // the screens are on and the timer has run, this is false.
    readonly property bool inputBlocked:
        root.screensBlanked || settleTimer.running

    // dpms enable returns well before the panels actually show anything, so
    // keep swallowing input briefly after the wake.
    Timer {
        id: settleTimer
        interval: 400
        repeat: false
    }

    onScreensBlankedChanged: {
        if (root.screensBlanked) {
            fingerRetry.stop();
            finger.abort();
            return;
        }
        settleTimer.restart();
        if (root.locked) {
            root._fingerQuickFails = 0;
            root.replayIntro();
            root.startFinger();
        }
    }

    // Defensive: if respond() runs before PAM has called responseRequired
    // (e.g. very-early submit at lock-open before the prompt arrived),
    // park the text here and submit it on the next responseRequired edge.
    property string _pendingResponse: ""

    // ---- Wallpaper ----
    //
    // The lock shows skwd's current wallpaper. When the last real screen goes
    // away, skwd swaps in the picture saved for its stand-in output "FALLBACK"
    // and keeps it until a real screen is back, so the file cannot be trusted
    // then. A change is only taken while at least one real screen exists.
    property string _lastStill: ""
    property string _lastThumb: ""
    readonly property string wallpaperPath: root._lastStill !== "" ? root._lastStill
        : (root._stillFromOutputs() || root._lastThumb)

    function _hasRealScreen() {
        for (const s of Quickshell.screens) {
            if (!Compositor.isStandInScreen(s.name)) return true;
        }
        return false;
    }

    // A still that some real screen shows right now, for when the shell
    // started after a video was applied and has not seen a picture yet.
    function _stillFromOutputs() {
        const o = WallpaperService.skwdOutputs;
        for (const n in o) {
            if (!Compositor.isStandInScreen(n) && o[n].type === "static" && o[n].path) return o[n].path;
        }
        return "";
    }

    // A video or scene cannot be drawn by Image, and its still is a small
    // thumbnail, so the lock keeps the last picture instead.
    function _takeWallpaper() {
        if (!root._hasRealScreen()) return;
        try {
            const w = JSON.parse(wallFile.text());
            if (w.path && (w.type === undefined || w.type === "static")) root._lastStill = w.path;
            else if (w.thumb) root._lastThumb = w.thumb;
        } catch (e) { }
    }

    FileView {
        id: wallFile
        path: Quickshell.env("HOME") + "/.cache/skwd-wall-v2/last-wallpaper.json"
        watchChanges: true
        onFileChanged: reload()
        onLoaded: root._takeWallpaper()
    }

    // ---- Lock face ----

    property bool awake: false          // the square with the field, not the clock
    property string buffer: ""          // the password being typed
    property string result: "waiting"   // waiting | verified | failed
    property string method: ""          // what let the user in
    property bool leaving: false        // exit animation running
    property int introSerial: 0         // bumped to draw the frame again
    readonly property bool fingerListening: finger.active

    property int _fingerQuickFails: 0
    property real _fingerStarted: 0

    // Something was done at the keyboard or mouse: show the field.
    function poke() {
        if (!root.locked || root.result === "verified") return;
        root.awake = true;
        awakeTimer.restart();
        root.startFinger();
    }

    // The mouse is ignored right after waking, so that the clock is seen.
    function pointerMoved() {
        if (!introHold.running && !root.inputBlocked) root.poke();
    }

    // Back to the clock.
    function dismiss() {
        if (root.result === "verified" || root.pamChecking) return;
        awakeTimer.stop();
        root.awake = false;
        root.buffer = "";
    }

    function submit() {
        if (root.pamChecking || root.inputBlocked || root.result === "verified") return;
        if (root.buffer.length > 0) root.respond(root.buffer);
    }

    function replayIntro() {
        root.dismiss();
        root.introSerial += 1;
        introHold.restart();
    }

    function succeed(by) {
        if (!root.locked || root.result === "verified") return;
        awakeTimer.stop();
        failTimer.stop();
        root.method = by;
        root.result = "verified";
        leaveTimer.restart();
        unlockTimer.restart();
    }

    function reject() {
        if (root.result === "verified") return;
        root.result = "failed";
        root.awake = true;
        failTimer.restart();
        awakeTimer.restart();
    }

    function startFinger() {
        if (!root.locked || root.screensBlanked || root.result === "verified") return;
        // Three instant failures mean there is no usable reader: stop trying.
        if (finger.active || fingerRetry.running || root._fingerQuickFails >= 3) return;
        root._fingerStarted = Date.now();
        finger.start();
    }

    function _resetFace() {
        awakeTimer.stop();
        failTimer.stop();
        leaveTimer.stop();
        unlockTimer.stop();
        root.awake = false;
        root.buffer = "";
        root.result = "waiting";
        root.method = "";
        root.leaving = false;
    }

    function _unlock() {
        root.locked = false;
        root.pamError = "";
        root.pamMessage = "";
        fingerRetry.stop();
        finger.abort();
        root._resetFace();
    }

    Timer { id: awakeTimer; interval: 10000; onTriggered: root.dismiss() }
    Timer { id: introHold; interval: 1500 }
    Timer { id: failTimer; interval: 1600; onTriggered: root.result = "waiting" }
    Timer { id: leaveTimer; interval: 650; onTriggered: root.leaving = true }
    // The unlock runs on its own clock, not on an animation finishing, so a
    // fault in the drawing can never keep an authenticated user locked out.
    Timer { id: unlockTimer; interval: 1300; onTriggered: root._unlock() }
    Timer { id: fingerRetry; interval: 1500; onTriggered: root.startFinger() }

    // A jump in the wall clock means the machine was suspended.
    Timer {
        interval: 1000
        repeat: true
        running: root.locked
        property real last: 0
        onRunningChanged: last = Date.now()
        onTriggered: {
            const t = Date.now();
            if (t - last > 5000) {
                root._fingerQuickFails = 0;
                finger.abort();
                fingerRetry.restart();
                root.replayIntro();
            }
            last = t;
        }
    }

    // ---- Public methods ----

    function lock() {
        // Asked to lock while the unlock animation is still running (lid
        // closed just after the finger): call the unlock off and stay locked.
        if (root.locked && root.result !== "verified") return;   // idempotent
        root._resetFace();
        root.pamError = "";
        root.pamMessage = "";
        root._fingerQuickFails = 0;
        root.locked = true;
        // Start PAM. Conversation will fire pamMessage / responseRequired.
        if (!pam.active) pam.active = true;
        root.startFinger();
    }

    function respond(text) {
        if (!pam.active) {
            // Edge case (very fast user at lock-open): surface tried to
            // submit before PAM had its first prompt out. Queue and kick.
            root._pendingResponse = text;
            pam.active = true;
            return;
        }
        if (pam.responseRequired) {
            // PAM is ready for input — submit. Clear any lingering error
            // so the status text returns to the prompt while we validate;
            // flip pamChecking on so the surface disables/dims the input.
            root.pamError = "";
            root.pamChecking = true;
            pam.respond(text);
        } else {
            // Shouldn't happen in practice — surface disables input while
            // pamChecking, so respond() can't be called mid-validation.
            // Queue defensively in case some other path triggers it.
            root._pendingResponse = text;
        }
    }

    // ---- PAM ----

    PamContext {
        id: pam
        config: "qslock"                 // /etc/pam.d/qslock — single line `auth include login`
        // user: ""  (empty = current user, which is what we want)

        onActiveChanged:    root.pamActive = pam.active
        onMessageChanged: {
            // Track the latest prompt for surfaces that want to show it; do
            // NOT touch pamError here — the auto-restart after a failed
            // attempt fires a fresh "Password:" message microseconds later,
            // which previously erased the error text instantly.
            root.pamMessage = pam.message || "";
        }
        // Whenever PAM signals it's ready for input, drain any queued
        // response (lock-open race only — see respond() comment).
        onResponseRequiredChanged: {
            if (pam.responseRequired && root._pendingResponse.length > 0) {
                const t = root._pendingResponse;
                root._pendingResponse = "";
                root.pamError = "";
                root.pamChecking = true;
                pam.respond(t);
            }
        }
        onCompleted: result => {
            // PAM finished — re-enable the input regardless of outcome.
            root.pamChecking = false;
            if (result === PamResult.Success) {
                // Authenticated. succeed() animates and then drops the lock.
                root.pamError = "";
                root.pamActive = false;
                root.succeed("Password");
            } else if (result === PamResult.Failed) {
                root.pamError = "Authentication failed";
                root.pamActive = false;
                root.buffer = "";
                root.reject();
                // Restart PAM so the user can immediately retry. The error
                // text persists until the next respond() (i.e. until the
                // user actually attempts a new password).
                Qt.callLater(() => {
                    if (root.locked) pam.active = true;
                });
            } else {
                // PamResult.Error — config or system fault. Surface this as
                // an error and let the user retry; logging for diagnosis.
                console.warn("[LockService] PAM error result:", result);
                root.pamError = "PAM error — try again";
                root.pamActive = false;
                root.buffer = "";
                root.reject();
                Qt.callLater(() => {
                    if (root.locked) pam.active = true;
                });
            }
        }
        onError: err => {
            console.warn("[LockService] PAM error:", err);
            root.pamChecking = false;
            root.pamError = "PAM error — try again";
        }
    }

    // ---- Fingerprint ----

    PamContext {
        id: finger
        configDirectory: Quickshell.shellDir + "/lock/pam"
        config: "fingerprint"

        // pam_fprintd reports a finger that did not match as an error message.
        onPamMessage: if (finger.messageIsError) root.reject()
        onCompleted: result => {
            if (!root.locked) return;
            if (result === PamResult.Success) {
                root.succeed("Finger");
                return;
            }
            // Timed out, too many misses, or no reader.
            root._fingerQuickFails = Date.now() - root._fingerStarted < 2000
                ? root._fingerQuickFails + 1 : 0;
            fingerRetry.restart();
        }
        onError: err => {
            console.warn("[LockService] fingerprint PAM error:", err);
            root._fingerQuickFails += 1;
            fingerRetry.restart();
        }
    }
}
