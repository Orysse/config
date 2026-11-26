import Quickshell
import Quickshell.Io
import Quickshell.Wayland
import QtQuick
import NixInfo
import "Launch.js" as Launch

// Launcher: a sheet dropping from the fil, like the feuille. The query on the left in large type,
// matches on the right. Type, arrows or Tab, Enter; Escape closes. Modes, each on its own key:
// apps and session actions, "=" for a sum (Super+D); clipboard history (Super+V); albums, played
// by Feishin (Super+M); workspace name (Super+Shift+P).
// Whatever outlives the shell (apps, wl-copy, the album request) is spawned by niri: restarting
// quickshell must not take it down.
PanelWindow {
    id: launcher
    required property string accent
    required property var now
    property bool calm: false

    readonly property color fg: "#" + NixInfo.palette.fg
    readonly property string sans: "Hanken Grotesk"
    readonly property string mono: "IBM Plex Mono"
    // From the screen, not the window: the window width follows visible, which follows u.
    readonly property real u: screen ? screen.width / 1920 : 1
    readonly property real sheetH: 330 * u
    // Six rows on screen, scrolled over the whole match list.
    readonly property int rows: 6
    readonly property int maxResults: 300

    property bool shown: false
    property string mode: "apps"
    property string query: ""
    property int selected: 0
    property int top: 0
    // Vim-style: typing in insert mode, Escape to normal mode (j/k, g/G, i/a, q).
    property bool normal: false
    onShownChanged: {
        query = "";
        selected = 0;
        top = 0;
        normal = false;
        if (shown) {
            keys.forceActiveFocus();
            if (mode === "clip")
                clipList.running = true;
        }
    }
    onQueryChanged: {
        selected = 0;
        top = 0;
    }
    function move(d) {
        selected = Math.max(0, Math.min(results.length - 1, selected + d));
        if (selected < top)
            top = selected;
        else if (selected >= top + rows)
            top = selected - rows + 1;
    }
    readonly property string label: ({ apps: "lancer", clip: "presse-papiers", albums: "albums", name: "nommer l'espace" })[mode]

    WlrLayershell.layer: WlrLayer.Overlay
    WlrLayershell.namespace: "platine-launcher"
    WlrLayershell.keyboardFocus: shown ? WlrKeyboardFocus.Exclusive : WlrKeyboardFocus.None
    exclusionMode: ExclusionMode.Ignore
    anchors {
        top: true
        left: true
        right: true
    }
    implicitHeight: sheetH
    color: "transparent"
    property real drop: shown ? 0 : -sheetH - 8
    Behavior on drop {
        NumberAnimation {
            duration: launcher.calm ? 0 : (launcher.shown ? 220 : 160)
            easing.type: Easing.OutCubic
        }
    }
    visible: drop > -sheetH - 7.5

    // Same key again closes; another mode's key switches to it.
    function open(m) {
        if (["apps", "clip", "albums", "name"].indexOf(m) < 0)
            return;
        if (shown && mode === m) {
            shown = false;
        } else if (shown) {
            mode = m;
            query = "";
            normal = false;
            if (m === "clip")
                clipList.running = true;
        } else {
            mode = m;
            shown = true;
        }
    }
    IpcHandler {
        target: "launcher"
        function toggle(): void {
            launcher.open("apps");
        }
        function open(mode: string): void {
            launcher.open(mode);
        }
    }

    readonly property var apps: DesktopEntries.applications.values.filter(e => !e.noDisplay)

    // Clipboard history, newest first, read each time the mode opens. Lines are "id\tpreview";
    // the preview is untrusted text, shown through PlainText only.
    property var clips: []
    Process {
        id: clipList
        command: [NixInfo.cliphist, "list"]
        stdout: StdioCollector {
            onStreamFinished: launcher.clips = text.split("\n").filter(l => /^\d+\t/.test(l)).slice(0, 500).map(l => ({
                name: l.slice(l.indexOf("\t") + 1).replace(/[\u0000-\u001f\u007f‪-‮⁦-⁩]/g, " ").slice(0, 160),
                clip: l.slice(0, l.indexOf("\t"))
            }))
        }
    }
    // Albums, from the follower's copy of the homelab's albums.json.
    property var albums: []
    FileView {
        path: NixInfo.runtime + "/albums.json"
        watchChanges: true
        onFileChanged: reload()
        onLoaded: {
            try {
                launcher.albums = JSON.parse(text()).filter(a => /^[A-Za-z0-9]{1,40}$/.test(a.id)).map(a => ({
                    name: a.artist + " — " + a.name,
                    genericName: a.year ? String(a.year) : "",
                    albumId: a.id
                }));
            } catch (e) {
                launcher.albums = [];
            }
        }
    }

    readonly property var results: {
        if (!shown || mode === "name")
            return [];
        if (mode === "clip")
            return Launch.filter(clips, query, maxResults);
        if (mode === "albums")
            return Launch.rank(albums, query, maxResults);
        if (query.startsWith("=")) {
            const v = Launch.calc(query.slice(1));
            return v === null ? [] : [{ name: String(+v.toPrecision(12)).replace(".", ","), genericName: "Entrée copie le résultat", copy: String(+v.toPrecision(12)) }];
        }
        return Launch.rank(apps.concat(Launch.sessionActions), query, maxResults);
    }

    Process {
        id: spawner
    }
    function spawn(argv) {
        spawner.command = [NixInfo.niri, "msg", "action", "spawn", "--"].concat(argv);
        spawner.running = true;
    }
    function launch(item) {
        if (mode === "name") {
            const name = query.trim();
            spawner.command = name ? [NixInfo.niri, "msg", "action", "set-workspace-name", name] : [NixInfo.niri, "msg", "action", "unset-workspace-name"];
            spawner.running = true;
        } else if (!item) {
            return;
        } else if (item.copy !== undefined) {
            spawn([NixInfo.launcherAct, "copy", item.copy]);
        } else if (item.clip !== undefined) {
            spawn([NixInfo.launcherAct, "clip", item.clip]);
        } else if (item.albumId !== undefined) {
            spawn([NixInfo.launcherAct, "album", item.albumId]);
        } else if (item.argv !== undefined) {
            spawn(item.argv);
        } else {
            const cmd = item.runInTerminal ? ["kitty", "-e"].concat(item.command) : item.command;
            if (cmd.length > 0)
                spawn(cmd);
        }
        shown = false;
    }

    Item {
        id: glass
        width: parent.width
        height: launcher.sheetH
        y: launcher.drop
        clip: true

        Item {
            id: keys
            focus: true
            Keys.onPressed: event => {
                const k = event.key, ctrl = event.modifiers & Qt.ControlModifier;
                // Both modes: Enter, arrows, Tab, Ctrl+J/K/N/P.
                if (k === Qt.Key_Return || k === Qt.Key_Enter)
                    launcher.launch(launcher.results[launcher.selected]);
                else if (k === Qt.Key_Down || k === Qt.Key_Tab || (ctrl && (k === Qt.Key_J || k === Qt.Key_N)))
                    launcher.move(1);
                else if (k === Qt.Key_Up || k === Qt.Key_Backtab || (ctrl && (k === Qt.Key_K || k === Qt.Key_P)))
                    launcher.move(-1);
                else if (launcher.normal) {
                    if (k === Qt.Key_Escape || k === Qt.Key_Q)
                        launcher.shown = false;
                    else if (k === Qt.Key_J)
                        launcher.move(1);
                    else if (k === Qt.Key_K)
                        launcher.move(-1);
                    else if (ctrl && k === Qt.Key_D)
                        launcher.move(launcher.rows / 2);
                    else if (ctrl && k === Qt.Key_U)
                        launcher.move(-launcher.rows / 2);
                    else if (event.text === "g")
                        launcher.move(-launcher.selected);
                    else if (event.text === "G")
                        launcher.move(launcher.results.length);
                    else if (event.text === "x")
                        launcher.query = launcher.query.slice(0, -1);
                    else if (event.text === "S" || event.text === "/") {
                        launcher.query = "";
                        launcher.normal = false;
                    } else if (["i", "a", "I", "A"].indexOf(event.text) >= 0)
                        launcher.normal = false;
                    else
                        return;
                } else if (k === Qt.Key_Escape)
                    launcher.normal = true;
                else if (k === Qt.Key_Backspace)
                    launcher.query = (event.modifiers & Qt.ControlModifier) ? "" : launcher.query.slice(0, -1);
                else if (event.key === Qt.Key_U && (event.modifiers & Qt.ControlModifier))
                    launcher.query = "";
                else if (event.text.length > 0 && event.text >= " " && !(event.modifiers & (Qt.ControlModifier | Qt.AltModifier)))
                    launcher.query = (launcher.query + event.text).slice(0, 64);
                else
                    return;
                event.accepted = true;
            }
        }

        // Same glass as the feuille, pinned to the screen.
        Backdrop {
            y: -glass.y
            width: launcher.width
            height: launcher.sheetH
            cover: launcher.now.cover || ""
            calm: launcher.calm
        }

        // Left: the query.
        PlainText {
            x: 110 * launcher.u
            y: 70 * launcher.u
            text: launcher.label + (launcher.normal ? "  ·  normal" : "")
            color: Qt.rgba(0xe0 / 255, 0xde / 255, 0xf4 / 255, 0.5)
            font.family: launcher.sans
            font.weight: Font.Bold
            font.pixelSize: 14 * launcher.u
            font.letterSpacing: 3 * launcher.u
            font.capitalization: Font.AllUppercase
        }
        PlainText {
            id: queryText
            x: 106 * launcher.u
            y: 100 * launcher.u
            width: 560 * launcher.u
            text: launcher.query
            elide: Text.ElideLeft
            color: launcher.fg
            font.family: launcher.sans
            font.weight: Font.Black
            font.pixelSize: 84 * launcher.u
            font.letterSpacing: -2 * launcher.u
        }
        // Caret: a piece of fil in the accent after the query, blinking while typing; a still
        // block in normal mode, like vim.
        Rectangle {
            id: caret
            x: queryText.x + Math.min(queryText.width, queryText.contentWidth) + 8 * launcher.u
            y: queryText.y + 18 * launcher.u
            width: (launcher.normal ? 44 : 6) * launcher.u
            height: 76 * launcher.u
            color: launcher.accent
            SequentialAnimation on opacity {
                running: launcher.shown && !launcher.calm && !launcher.normal
                onRunningChanged: if (!running) caret.opacity = launcher.normal ? 0.6 : 1
                loops: Animation.Infinite
                NumberAnimation { to: 0.2; duration: 600; easing.type: Easing.InOutQuad }
                NumberAnimation { to: 1; duration: 600; easing.type: Easing.InOutQuad }
            }
        }

        // Right: the matches, the selected one in full white behind a short accent bar.
        PlainText {
            x: 760 * launcher.u
            y: 70 * launcher.u
            visible: launcher.results.length === 0 && launcher.mode !== "name"
            text: "rien"
            color: Qt.rgba(0xe0 / 255, 0xde / 255, 0xf4 / 255, 0.35)
            font.family: launcher.sans
            font.weight: Font.Bold
            font.pixelSize: 30 * launcher.u
        }
        Column {
            x: 760 * launcher.u
            y: 58 * launcher.u
            width: parent.width - x - 110 * launcher.u
            Repeater {
                model: launcher.results.slice(launcher.top, launcher.top + launcher.rows)
                Item {
                    id: row
                    required property var modelData
                    required property int index
                    readonly property bool sel: index + launcher.top === launcher.selected
                    width: parent.width
                    height: 40 * launcher.u
                    Rectangle {
                        x: -26 * launcher.u
                        anchors.verticalCenter: parent.verticalCenter
                        width: 14 * launcher.u
                        height: 4 * launcher.u
                        color: launcher.accent
                        visible: row.sel
                    }
                    PlainText {
                        id: appName
                        anchors.verticalCenter: parent.verticalCenter
                        text: row.modelData.name
                        color: row.sel ? launcher.fg : rowHover.containsMouse ? Qt.rgba(0xe0 / 255, 0xde / 255, 0xf4 / 255, 0.75) : Qt.rgba(0xe0 / 255, 0xde / 255, 0xf4 / 255, 0.45)
                        font.family: launcher.sans
                        font.weight: Font.Bold
                        font.pixelSize: 28 * launcher.u
                    }
                    PlainText {
                        anchors.left: appName.right
                        anchors.leftMargin: 16 * launcher.u
                        anchors.baseline: appName.baseline
                        width: parent.width - appName.width - 16 * launcher.u
                        visible: row.sel
                        text: row.modelData.genericName || row.modelData.comment || ""
                        elide: Text.ElideRight
                        color: Qt.rgba(0xe0 / 255, 0xde / 255, 0xf4 / 255, 0.5)
                        font.family: launcher.mono
                        font.pixelSize: 15 * launcher.u
                    }
                    MouseArea {
                        id: rowHover
                        anchors.fill: parent
                        hoverEnabled: true
                        cursorShape: Qt.PointingHandCursor
                        onClicked: launcher.launch(row.modelData)
                    }
                }
            }
        }

        // The fil at the bottom edge, in the accent.
        Rectangle {
            anchors.bottom: parent.bottom
            width: parent.width
            height: 4
            color: launcher.accent
        }
    }
}
