import Quickshell
import Quickshell.Io
import Quickshell.Wayland
import Quickshell.Services.Pam
import QtQuick
import NixInfo

// Lock screen (ext-session-lock). If the shell dies while locked, niri keeps the session locked.
// Password and fingerprint run as two PAM conversations; the first success unlocks.
Item {
    id: root
    required property var now
    required property string accent
    property string veil: "#" + NixInfo.palette.bg0
    property string status: ""
    property bool busy: false
    property bool fingerAvailable: true
    readonly property bool locked: lock.locked
    property bool calm: false
    // The glyph lives in each lock surface (its own context): it listens for this.
    signal refused()

    // A curtain that looks exactly like the lock screen, outside the session lock, so it can
    // move over the real desktop: it drops before locking and rises after unlocking.
    // The session is not locked during the 420 ms drop (accepted: local attacker out of scope).
    // 0: covering the screen, -1: above it.
    property real curtain: -1
    property bool curtainOn: false
    function lockNow() {
        if (lock.locked || root.curtainOn)
            return;
        root.status = "";
        if (root.calm) {
            engage();
            return;
        }
        root.curtainOn = true;
        drop.restart();
    }
    function engage() {
        lock.locked = true;
        root.fingerAvailable = true;
        finger.start();
    }
    function unlock() {
        finger.abort();
        password.abort();
        root.busy = false;
        if (root.calm) {
            lock.locked = false;
            return;
        }
        root.curtain = 0;
        root.curtainOn = true;
        rise.restart();
    }
    SequentialAnimation {
        id: drop
        NumberAnimation { target: root; property: "curtain"; from: -1; to: 0; duration: 420; easing.type: Easing.OutCubic }
        ScriptAction { script: root.engage() }
        // Let the lock surface map under the curtain before it goes.
        PauseAnimation { duration: 200 }
        PropertyAction { target: root; property: "curtainOn"; value: false }
    }
    SequentialAnimation {
        id: rise
        // The curtain maps under the lock surface first, then the lock lets go.
        PauseAnimation { duration: 80 }
        ScriptAction { script: lock.locked = false }
        PauseAnimation { duration: 60 }
        NumberAnimation { target: root; property: "curtain"; from: 0; to: -1; duration: 460; easing.type: Easing.InOutCubic }
        PropertyAction { target: root; property: "curtainOn"; value: false }
    }
    Variants {
        model: Quickshell.screens
        PanelWindow {
            required property var modelData
            screen: modelData
            WlrLayershell.layer: WlrLayer.Overlay
            WlrLayershell.namespace: "platine-curtain"
            WlrLayershell.keyboardFocus: WlrKeyboardFocus.None
            exclusionMode: ExclusionMode.Ignore
            anchors {
                top: true
                bottom: true
                left: true
                right: true
            }
            color: "transparent"
            mask: Region {}
            visible: root.curtainOn
            Item {
                width: parent.width
                height: parent.height
                y: root.curtain * height
                clip: true
                Rectangle {
                    anchors.fill: parent
                    color: "#" + NixInfo.palette.bg0
                }
                LockLayout {
                    calm: root.calm
                    cover: root.now.cover ? "file://" + root.now.cover : ""
                    album: root.now.album || ""
                    meta: [root.now.artist, root.now.year, root.now.track].filter(x => x).join("  ·  ")
                    glyph: "\u{f0237}"
                    glyphColor: root.accent
                    veil: root.veil
                }
            }
        }
    }

    IpcHandler {
        target: "lock"
        function lock(): void {
            root.lockNow();
        }
    }

    PamContext {
        id: password
        config: "platine-lock"
        property string pending: ""
        onPamMessage: {
            if (responseRequired) {
                respond(pending);
                pending = "";
            }
        }
        onCompleted: result => {
            root.busy = false;
            if (result === PamResult.Success) {
                root.unlock();
            } else {
                root.status = "refused";
                root.refused();
            }
        }
        onError: {
            root.busy = false;
            pending = "";
        }
    }
    PamContext {
        id: finger
        config: "platine-lock-fingerprint"
        // pam_fprintd retries forever and reports a bad finger as an error message.
        onPamMessage: {
            if (messageIsError && lock.locked) {
                root.status = "refused";
                root.refused();
            }
        }
        // With max-tries=-1 the conversation only ends on success, or when the reader or fprintd goes away.
        onCompleted: result => {
            if (result === PamResult.Success)
                root.unlock();
            else
                root.fingerAvailable = false;
        }
        // No reader or fprintd down: show the password glyph and stop retrying.
        onError: root.fingerAvailable = false
    }

    WlSessionLock {
        id: lock
        WlSessionLockSurface {
            color: "#" + NixInfo.palette.bg0

            LockLayout {
                id: layout
                calm: root.calm
                cover: root.now.cover ? "file://" + root.now.cover : ""
                album: root.now.album || ""
                meta: [root.now.artist, root.now.year, root.now.track].filter(x => x).join("  ·  ")
                // Fingerprint glyph while the reader listens, a password field glyph otherwise.
                glyph: root.fingerAvailable ? "\u{f0237}" : "\u{f07f5}"
                glyphColor: root.status !== "" ? "#" + NixInfo.palette.red : root.accent
                veil: root.veil
                count: field.length
                // The glyph lives in each lock surface (its own context): it listens for this.
                Connections {
                    target: root
                    function onRefused() {
                        layout.shake();
                    }
                }
            }
            Secret {
                id: field
                width: 1
                height: 1
                opacity: 0
                focus: true
                enabled: !root.busy
                onTextChanged: if (text !== "") root.status = ""
                onAccepted: {
                    if (text === "")
                        return;
                    root.status = "";
                    root.busy = true;
                    password.pending = text;
                    text = "";
                    password.start();
                }
            }
            Component.onCompleted: field.forceActiveFocus()
        }
    }
}
