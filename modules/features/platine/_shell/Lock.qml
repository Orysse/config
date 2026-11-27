import Quickshell
import Quickshell.Io
import Quickshell.Wayland
import Quickshell.Services.Pam
import Quickshell.Services.Mpris
import QtQuick
import QtQuick.Effects
import NixInfo
import "Player.js" as Player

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
    // Kept here rather than bound to lock.locked: WlSessionLock does not signal its release, so a
    // binding stayed true after unlocking (and the power button suspended an unlocked session).
    property bool locked: false
    property bool calm: false
    // The glyph lives in each lock surface (its own context): it listens for this.
    signal refused()

    // A curtain that looks exactly like the lock screen, outside the session lock, so it can
    // play over the real desktop: it comes up as equaliser bands, the fil riding their tops, before
    // locking; after unlocking its bands fall under gravity, the fil still on their tops.
    // The session is not locked during the 480 ms reveal (accepted: local attacker out of scope).
    // 0: hidden, 1: covering the screen.
    property real curtain: 0
    property bool curtainOn: false
    property real seed: 1.3
    // Unlocking: the curtain falls (bands under gravity, peak marks) instead of folding back.
    property bool releasing: false
    function lockNow() {
        if (lock.locked || root.curtainOn)
            return;
        root.status = "";
        if (root.calm) {
            engage();
            return;
        }
        root.seed = Math.random() * 6;
        root.releasing = false;
        root.curtainOn = true;
        drop.restart();
    }
    function engage() {
        lock.locked = true;
        root.locked = true;
        root.fingerAvailable = true;
        finger.start();
    }
    function unlock() {
        finger.abort();
        password.abort();
        root.busy = false;
        if (root.calm) {
            lock.locked = false;
            root.locked = false;
            return;
        }
        root.curtain = 1;
        root.releasing = true;
        root.curtainOn = true;
        rise.restart();
    }
    SequentialAnimation {
        id: drop
        NumberAnimation { target: root; property: "curtain"; from: 0; to: 1; duration: 480 }
        ScriptAction { script: root.engage() }
        // Let the lock surface map under the curtain before it goes.
        PauseAnimation { duration: 200 }
        PropertyAction { target: root; property: "curtainOn"; value: false }
    }
    SequentialAnimation {
        id: rise
        // The curtain maps under the lock surface first, then the lock lets go.
        PauseAnimation { duration: 80 }
        ScriptAction { script: { lock.locked = false; root.locked = false; } }
        PauseAnimation { duration: 60 }
        NumberAnimation { target: root; property: "curtain"; from: 1; to: 0; duration: 560 }
        PropertyAction { target: root; property: "curtainOn"; value: false }
    }

    // The playing track, for the fil and the controls.
    readonly property var player: Player.pick(Mpris.players.values)
    readonly property bool playing: player !== null && player.playbackState === MprisPlaybackState.Playing
    readonly property real progress: player && player.length > 0 ? Math.min(1, player.position / player.length) : -1
    Timer {
        running: (root.locked || root.curtainOn) && root.player !== null
        interval: 1000
        repeat: true
        triggeredOnStart: true
        onTriggered: root.player.positionChanged()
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
                id: curtainContent
                anchors.fill: parent
                layer.enabled: true
                layer.effect: MultiEffect {
                    maskEnabled: true
                    maskSource: reveal.mask
                }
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
                    playing: root.playing
                    progress: root.progress
                    filColor: root.accent
                }
            }
            EqReveal {
                id: reveal
                anchors.fill: parent
                t: root.curtain
                seed: root.seed
                falling: root.releasing
                accent: root.accent
            }
        }
    }

    // Locked on the player (Tab on the lock): the lock shows the whole player (pages, picker,
    // command line) and nothing else is reachable. Escape from a page asks for the password,
    // Escape there goes back to the player. The fingerprint works throughout.
    property bool playerMode: false
    property bool typing: false
    onLockedChanged: if (!locked) {
        playerMode = false;
        typing = false;
    }

    IpcHandler {
        target: "lock"
        function lock(): void {
            if (!root.locked)
                root.playerMode = false;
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
            id: surface
            color: "#" + NixInfo.palette.bg0

            LockLayout {
                id: layout
                // Cross-fades with the player (player mode): the password comes up as the player goes.
                opacity: !deckLoader.item || root.typing ? 1 : 0
                visible: opacity > 0
                Behavior on opacity {
                    NumberAnimation {
                        duration: root.calm ? 0 : 260
                        easing.type: Easing.OutCubic
                    }
                }
                calm: root.calm
                cover: root.now.cover ? "file://" + root.now.cover : ""
                album: root.now.album || ""
                meta: [root.now.artist, root.now.year, root.now.track].filter(x => x).join("  ·  ")
                // Fingerprint glyph while the reader listens, a password field glyph otherwise.
                glyph: root.fingerAvailable ? "\u{f0237}" : "\u{f07f5}"
                glyphColor: root.status !== "" ? "#" + NixInfo.palette.red : root.accent
                veil: root.veil
                playing: root.playing
                progress: root.progress
                filColor: root.accent
                controls: root.player !== null
                onControl: action => {
                    const p = root.player;
                    if (!p)
                        return;
                    if (action === "previous" && p.canGoPrevious)
                        p.previous();
                    else if (action === "toggle" && p.canTogglePlaying)
                        p.togglePlaying();
                    else if (action === "next" && p.canGoNext)
                        p.next();
                }
                count: field.length
                // The glyph lives in each lock surface (its own context): it listens for this.
                Connections {
                    target: root
                    function onRefused() {
                        layout.shake();
                    }
                }
            }
            // Player mode: the whole player, on the main screen, until Escape asks for the password.
            // A fresh deck each lock; it starts on the listening page.
            Loader {
                id: deckLoader
                anchors.fill: parent
                active: root.playerMode && surface.screen === Quickshell.screens[0]
                opacity: root.typing ? 0 : 1
                visible: opacity > 0
                Behavior on opacity {
                    NumberAnimation {
                        duration: root.calm ? 0 : 260
                        easing.type: Easing.OutCubic
                    }
                }
                sourceComponent: PlayerDeck {
                    now: root.now
                    readOnly: true
                    accent: root.accent
                    veil: root.veil
                    calm: root.calm
                    Component.onCompleted: page = "playing"
                    onPageChanged: if (page === "")
                        root.typing = true
                }
            }
            Connections {
                target: root
                function onTypingChanged() {
                    if (root.typing)
                        field.forceActiveFocus();
                    else if (deckLoader.item)
                        deckLoader.item.page = deckLoader.item.lastPage;
                }
            }
            PlainText {
                visible: root.playerMode && root.typing
                anchors.horizontalCenter: parent.horizontalCenter
                anchors.bottom: parent.bottom
                anchors.bottomMargin: 40
                text: "mot de passe  ·  échap  retour au lecteur"
                color: Qt.rgba(0xe0 / 255, 0xde / 255, 0xf4 / 255, 0.35)
                font.family: "IBM Plex Mono"
                font.pixelSize: 14
            }
            Secret {
                id: field
                width: 1
                height: 1
                opacity: 0
                focus: true
                // In player mode the field takes nothing until Escape left the player.
                enabled: !root.busy && (!root.playerMode || root.typing)
                Keys.onEscapePressed: if (root.playerMode) {
                    text = "";
                    root.typing = false;
                }
                // Tab: from the plain lock to the player, or back to it from the password.
                Keys.onTabPressed: {
                    text = "";
                    root.typing = false;
                    root.playerMode = true;
                }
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
            Component.onCompleted: if (!deckLoader.item)
                field.forceActiveFocus()
        }
    }
}
