import Quickshell
import Quickshell.Io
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
    MusicMode {
        screen: Quickshell.screens[0]
        now: shell.now
        accent: shell.accent
        veil: shell.veil
        calm: shell.calm
    }
    Launcher {
        screen: Quickshell.screens[0]
        now: shell.now
        accent: shell.accent
        calm: shell.calm
    }
    Capture {
        id: captureCard
        screen: Quickshell.screens[0]
        accent: shell.accent
        calm: shell.calm
    }
    Feuille {
        id: feuille
        screen: Quickshell.screens[0]
        now: shell.now
        accent: shell.accent
        calm: shell.calm
        workspaces: shell.rev >= 0 ? Object.values(shell.niri.workspaces).filter(w => w.output === Quickshell.screens[0].name).sort((a, b) => a.idx - b.idx) : []
    }
}
