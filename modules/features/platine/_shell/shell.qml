import Quickshell
import Quickshell.Io
import QtQuick
import NixInfo
import "NiriState.js" as NiriState

ShellRoot {
    id: shell
    property string accent: "#" + NixInfo.palette.accent
    property var niri: NiriState.empty()
    property int rev: 0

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
                NiriState.apply(shell.niri, event);
                shell.rev++;
            }
        }
    }

    Notifs {}
    Osd {}

    Variants {
        model: Quickshell.screens
        Wall {
            onAccentChanged: shell.accent = accent
        }
    }
    Variants {
        model: Quickshell.screens
        Fil {
            accent: shell.accent
            columns: shell.rev >= 0 ? NiriState.columns(shell.niri, modelData.name) : []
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
    Feuille {
        screen: Quickshell.screens[0]
        now: shell.now
        accent: shell.accent
        columns: shell.rev >= 0 ? NiriState.columns(shell.niri, Quickshell.screens[0].name) : []
        workspaces: shell.rev >= 0 ? Object.values(shell.niri.workspaces).filter(w => w.output === Quickshell.screens[0].name).sort((a, b) => a.idx - b.idx) : []
    }
}
