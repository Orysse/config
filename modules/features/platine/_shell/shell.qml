import Quickshell
import Quickshell.Io
import Quickshell.Wayland
import QtQuick
import NixInfo
import "NiriState.js" as NiriState

ShellRoot {
    id: shell
    property string accent: "#" + NixInfo.palette.accent
    property string veil: "#" + NixInfo.palette.bg0
    property var niri: NiriState.empty()
    property int rev: 0
    // Calm mode: opaque glass, no animation. Persisted in $runtime/calm ("on" or "off").
    property bool calm: false
    FileView {
        id: calmFile
        path: NixInfo.runtime + "/calm"
        atomicWrites: true
        onLoaded: shell.calm = text().trim() === "on"
    }
    FileView {
        id: calmKdl
        path: NixInfo.runtime + "/calm.kdl"
        atomicWrites: true
        blockLoading: true
    }
    function setCalm(on) {
        shell.calm = on;
        calmFile.setText(on ? "on\n" : "off\n");
        calmKdl.setText(on ? "animations {\n    off\n}\n" : "");
    }
    // Stiffness of the sheets' spring (feuille, launcher), tunable live to find the right weight:
    // quickshell ipc call anim stiffness <100-1500>   (400: about 460 ms to settle)
    property real sheetStiffness: 400
    IpcHandler {
        target: "anim"
        function stiffness(k: int): void {
            shell.sheetStiffness = Math.max(100, Math.min(1500, k));
        }
    }
    IpcHandler {
        target: "calm"
        function toggle(): void { shell.setCalm(!shell.calm); }
        function on(): void { shell.setCalm(true); }
        function off(): void { shell.setCalm(false); }
    }


    // niri's event stream: the full state first, then increments.
    Socket {
        path: Quickshell.env("NIRI_SOCKET")
        connected: true
        onConnectedChanged: {
            if (connected) {
                write('"EventStream"\n');
                flush();
            }
        }
        parser: SplitParser {
            onRead: line => {
                let event;
                try {
                    event = JSON.parse(line);
                } catch (e) {
                    return;
                }
                if (event.Ok !== undefined || event.Err !== undefined)
                    return;
                if (event.ScreenshotCaptured)
                    captureCard.show(event.ScreenshotCaptured.path);
                // The player is a virtual workspace: switching workspace leaves it.
                if (event.WorkspaceActivated && event.WorkspaceActivated.focused && shell.playerPage !== "")
                    shell.playerPage = "";
                NiriState.apply(shell.niri, event);
                shell.rev++;
            }
        }
    }

    Notifs {
        now: shell.now
        accent: shell.accent
        calm: shell.calm
    }
    Osd {
        id: osdItem
        screen: Quickshell.screens[0]
        columns: shell.rev >= 0 ? NiriState.columns(shell.niri, Quickshell.screens[0].name) : []
        accent: shell.accent
        calm: shell.calm
    }
    Lock {
        id: lockItem
        veil: shell.veil
        now: shell.now
        accent: shell.accent
        calm: shell.calm
    }
    Session {
        id: session
        screen: Quickshell.screens[0]
        now: shell.now
        accent: shell.accent
        calm: shell.calm
        locked: lockItem.locked
    }
    Prompt {
        screen: Quickshell.screens[0]
        accent: shell.accent
        calm: shell.calm
    }

    Variants {
        model: Quickshell.screens
        Wall {
            onAccentChanged: shell.accent = accent
            onVeilChanged: shell.veil = veil
            calm: shell.calm
        }
    }
    Variants {
        model: Quickshell.screens
        // One fil per screen; during a workspace switch the trace is the fil.
        Scope {
            id: perScreen
            required property var modelData
            Fil {
                id: filItem
                modelData: perScreen.modelData
                accent: shell.accent
                calm: shell.calm
                columns: shell.rev >= 0 ? NiriState.columns(shell.niri, perScreen.modelData.name) : []
                // The feuille carries the fil at its bottom edge while it is open.
                // Hidden while the feuille carries it, or while the gauge stands in for it.
                lowered: (feuille.shown && perScreen.modelData === feuille.screen) || (osdItem.visible && perScreen.modelData === osdItem.screen)
                traceCover: trace.cover
                casting: shell.rev >= 0 && NiriState.casting(shell.niri)
                trackX: trace.trackX
            }
            Connections {
                target: shell
                function onPlayerLap(goingDown) {
                    if (perScreen.modelData === Quickshell.screens[0])
                        trace.lap(goingDown);
                }
            }
            // A neighbouring workspace nudges the fil instead of the full lap.
            Connections {
                target: trace
                function onStepped(dir) {
                    filItem.nudge(dir);
                }
            }
            Trace {
                columns: filItem.columns
                id: trace
                modelData: perScreen.modelData
                accent: shell.accent
                calm: shell.calm
                activeIdx: {
                    const w = shell.rev >= 0 ? Object.values(shell.niri.workspaces).find(w => w.output === perScreen.modelData.name && w.is_active) : null;
                    return w ? w.idx : -1;
                }
            }
        }
    }
    property var now: ({})
    FileView {
        path: NixInfo.runtime + "/now.json"
        watchChanges: true
        onFileChanged: reload()
        onLoaded: {
            try {
                shell.now = JSON.parse(text());
            } catch (e) {}
        }
    }
    // AutoDJ (platine-nd autodj): the queue tops itself up with songs close to the current one.
    property bool autodj: false
    FileView {
        path: NixInfo.runtime + "/autodj"
        watchChanges: true
        onFileChanged: reload()
        onLoaded: shell.autodj = text().trim() === "on"
    }
    function toggleAutodj() {
        Quickshell.execDetached([NixInfo.nd, "autodj", "toggle"]);
    }
    // The player: three pages and the search (?), one open at a time (Super+P; Tab on the lock shows it there).
    // quickshell ipc call player open <home|library|playing|search|visual>   (the open page again closes it)
    property alias playerPage: playerDeck.page
    // Entering and leaving it laps the screen like a workspace jump (down in, up out).
    signal playerLap(bool goingDown)
    property bool playerOpen: playerPage !== ""
    onPlayerOpenChanged: playerLap(playerOpen)
    IpcHandler {
        target: "player"
        function open(page: string): void {
            if (["home", "library", "playing", "search", "visual"].indexOf(page) < 0)
                return;
            shell.playerPage = shell.playerPage === page ? "" : page;
        }
        // Mod+1..9 call it: niri emits nothing when the target is already the current workspace.
        function close(): void {
            shell.playerPage = "";
        }
    }
    PanelWindow {
        screen: Quickshell.screens[0]
        WlrLayershell.layer: WlrLayer.Overlay
        WlrLayershell.namespace: "platine-player"
        WlrLayershell.keyboardFocus: shell.playerPage !== "" ? WlrKeyboardFocus.Exclusive : WlrKeyboardFocus.None
        exclusionMode: ExclusionMode.Ignore
        anchors {
            top: true
            bottom: true
            left: true
            right: true
        }
        color: "transparent"
        visible: shell.playerPage !== "" || playerDeck.showing
        PlayerDeck {
            id: playerDeck
            anchors.fill: parent
            now: shell.now
            accent: shell.accent
            veil: shell.veil
            calm: shell.calm
            autodj: shell.autodj
            onToggleAutodj: shell.toggleAutodj()
        }
    }
    Launcher {
        id: launcher
        stiffness: shell.sheetStiffness
        screen: Quickshell.screens[0]
        now: shell.now
        accent: shell.accent
        calm: shell.calm
    }
    // Super+Space: the shell's leader, letters after the nvim habits (f find, c clipboard…).
    Leader {
        screen: Quickshell.screens[0]
        accent: shell.accent
        calm: shell.calm
        entries: [
            { key: "f", desc: "lancer", run: () => launcher.open("apps") },
            { key: "m", desc: "chercher la musique", run: () => shell.playerPage = "search" },
            { key: "p", desc: "lecteur", run: () => shell.playerPage = playerDeck.lastPage },
            { key: "c", desc: "presse-papiers", run: () => launcher.open("clip") },
            { key: "n", desc: "nommer l'espace", run: () => launcher.open("name") },
            { key: "b", desc: "feuille", run: () => feuille.shown = !feuille.shown },
            { key: "l", desc: "verrouiller", run: () => { lockItem.playerMode = false; lockItem.lockNow(); } },
            { key: "L", desc: "verrouiller sur le lecteur", run: () => { lockItem.playerMode = true; lockItem.typing = false; lockItem.lockNow(); } },
            { key: "s", desc: "session", run: () => session.shown = true },
            { key: "z", desc: "mode calme", run: () => shell.setCalm(!shell.calm) }
        ]
    }
    Capture {
        id: captureCard
        screen: Quickshell.screens[0]
        accent: shell.accent
        calm: shell.calm
    }
    Feuille {
        id: feuille
        stiffness: shell.sheetStiffness
        screen: Quickshell.screens[0]
        now: shell.now
        accent: shell.accent
        calm: shell.calm
        autodj: shell.autodj
        onToggleAutodj: shell.toggleAutodj()
        workspaces: shell.rev >= 0 ? Object.values(shell.niri.workspaces).filter(w => w.output === Quickshell.screens[0].name).sort((a, b) => a.idx - b.idx) : []
    }
}
