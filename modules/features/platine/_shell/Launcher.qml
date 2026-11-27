import Quickshell
import Quickshell.Io
import Quickshell.Wayland
import QtQuick
import NixInfo
import "Curves.js" as Curves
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
    // The human voice: what is said or sung, beside the grotesque that structures.
    readonly property string serif: "IBM Plex Serif"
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
        if (!shown)
            arpeggio = !calm;
        if (shown) {
            arpeggioWindow.restart();
            keys.forceActiveFocus();
            if (mode === "clip")
                clipList.running = true;
        }
    }
    // Armed while closed, disarmed shortly after opening: the rows created by the opening play
    // the arpeggio, the ones typing creates do not.
    property bool arpeggio: !calm
    Timer {
        id: arpeggioWindow
        interval: 340
        onTriggered: launcher.arpeggio = false
    }
    // The pool is emptied once the sheet is gone, so the next opening plays the arpeggio again.
    onVisibleChanged: if (!visible) {
        pool.clear();
        byKey = {};
    }
    onQueryChanged: {
        if (shown && !calm)
            beat.restart();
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
    // Input stays on the sheet only.
    implicitHeight: sheetH + 18 * u
    mask: Region {
        item: glass
    }
    color: "transparent"
    // travel runs 0 -> 1 in time; the spring turns it into the position.
    // The shell's spring (Curves.js), soft for a full-width sheet; tunable live (ipc anim).
    property real stiffness: Curves.sheetStiffness
    property real travel: shown ? 1 : 0
    Behavior on travel {
        id: travelB
        NumberAnimation {
            duration: launcher.calm ? 0 : ((travelB.targetValue > 0.5) ? Curves.springMs(launcher.stiffness) : Curves.leaveMs)
        }
    }
    readonly property real drop: -(sheetH + 8) * (1 - (shown ? Curves.spring(travel) : 1 - Curves.spring(1 - travel)))
    // Mapped as soon as it opens, so the whole drop is seen.
    visible: shown || drop > -sheetH - 7.5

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
    // Albums, listed from Navidrome by the follower.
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
        // Session actions only once something is typed: no "Éteindre" one arrow away.
        return Launch.rank(query.trim() ? apps.concat(Launch.sessionActions) : apps, query, maxResults);
    }


    // The rows on screen, and the pool of row items behind them (see rowsBox).
    function keyOf(e) {
        return String(e.id || e.albumId || e.clip || e.copy || e.name);
    }
    readonly property var shownRows: results.slice(top, top + rows)
    readonly property var shownKeys: shownRows.map(keyOf)
    property var byKey: ({})
    ListModel {
        id: pool
    }
    // Driven by results and top (read elsewhere, so always evaluated); a handler on shownRows alone
    // never ran: nothing read shownRows before the pool had rows.
    onResultsChanged: syncPool()
    onTopChanged: syncPool()
    function syncPool() {
        // From results directly: when this runs, the shownRows binding may not be updated yet.
        const rowsNow = results.slice(top, top + rows), keysNow = rowsNow.map(keyOf);
        const map = Object.assign({}, byKey);
        rowsNow.forEach(e => map[keyOf(e)] = e);
        byKey = map;
        const have = new Set();
        for (let i = 0; i < pool.count; i++)
            have.add(pool.get(i).key);
        keysNow.forEach(k => {
            if (!have.has(k))
                pool.append({ key: k });
        });
        // Rows off screen are kept a little (they fade out), then dropped.
        for (let i = pool.count - 1; i >= 0 && pool.count > 24; i--)
            if (keysNow.indexOf(pool.get(i).key) < 0)
                pool.remove(i);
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
            // Each keystroke is a small beat.
            transformOrigin: Item.Left
            NumberAnimation on scale {
                id: beat
                running: false
                from: 1.06
                to: 1
                duration: 150
                easing.type: Easing.OutCubic
            }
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
        // The selection marker glides from row to row instead of jumping.
        Rectangle {
            x: 734 * launcher.u
            y: (58 + 18 + (launcher.selected - launcher.top) * 40) * launcher.u
            width: 14 * launcher.u
            height: 4 * launcher.u
            color: launcher.accent
            visible: launcher.results.length > 0 && launcher.mode !== "name"
            Behavior on y {
                enabled: !launcher.calm
                NumberAnimation {
                    duration: 220
                    easing.type: Easing.OutBack
                    easing.overshoot: 1.4
                }
            }
        }
        // Rows live in a pool keyed by result: one that stays on screen when the query changes
        // glides to its new place instead of being redrawn; a new one comes in, a gone one fades.
        Item {
            id: rowsBox
            x: 760 * launcher.u
            y: 58 * launcher.u
            width: parent.width - x - 110 * launcher.u
            height: launcher.rows * 40 * launcher.u
            Repeater {
                model: pool
                Item {
                    id: row
                    required property string key
                    readonly property int pos: launcher.shownKeys.indexOf(key)
                    readonly property var entry: launcher.byKey[key] ?? null
                    readonly property bool sel: pos >= 0 && pos + launcher.top === launcher.selected
                    readonly property real level: row.entry && launcher.mode !== "clip" ? Launch.score(row.entry, launcher.query) : 0
                    width: rowsBox.width
                    height: 40 * launcher.u
                    y: Math.max(0, pos) * height
                    Behavior on y {
                        enabled: !launcher.calm
                        NumberAnimation {
                            duration: 280
                            easing.type: Easing.OutBack
                            easing.overshoot: 1.2
                        }
                    }
                    // Present while on screen; the arpeggio (below) brings the first ones in.
                    property real arrive: 1
                    opacity: (pos >= 0 ? 1 : 0) * arrive
                    Behavior on opacity {
                        enabled: !launcher.calm && !arp.running
                        NumberAnimation {
                            duration: 160
                        }
                    }
                    visible: opacity > 0.01 && entry !== null
                    // Arpeggio: on opening, the rows land one after the other, 35 ms apart.
                    transform: Translate {
                        id: rowShift
                    }
                    Component.onCompleted: if (launcher.arpeggio) {
                        arrive = 0;
                        arp.start();
                    }
                    ParallelAnimation {
                        id: arp
                        SequentialAnimation {
                            PauseAnimation { duration: 320 + Math.max(0, row.pos) * 35 }
                            NumberAnimation { target: row; property: "arrive"; from: 0; to: 1; duration: 200; easing.type: Easing.OutCubic }
                        }
                        SequentialAnimation {
                            PauseAnimation { duration: 320 + Math.max(0, row.pos) * 35 }
                            NumberAnimation { target: rowShift; property: "x"; from: -46 * launcher.u; to: 0; duration: 300; easing.type: Easing.OutBack; easing.overshoot: 1.6 }
                        }
                    }
                    PlainText {
                        id: appName
                        anchors.verticalCenter: parent.verticalCenter
                        text: row.entry ? row.entry.name : ""
                        width: Math.min(implicitWidth, row.width * 0.7)
                        elide: Text.ElideRight
                        color: row.sel ? launcher.fg : rowHover.containsMouse ? Qt.rgba(0xe0 / 255, 0xde / 255, 0xf4 / 255, 0.75) : Qt.rgba(0xe0 / 255, 0xde / 255, 0xf4 / 255, 0.45)
                        font.family: launcher.sans
                        font.weight: Font.Bold
                        font.pixelSize: 28 * launcher.u
                    }
                    PlainText {
                        anchors.left: appName.right
                        anchors.leftMargin: 16 * launcher.u
                        anchors.baseline: appName.baseline
                        width: parent.width - appName.width - 110 * launcher.u
                        visible: row.sel
                        text: row.entry ? (row.entry.genericName || row.entry.comment || "") : ""
                        elide: Text.ElideRight
                        color: Qt.rgba(0xe0 / 255, 0xde / 255, 0xf4 / 255, 0.5)
                        font.family: launcher.serif
                        font.italic: true
                        font.pixelSize: 18 * launcher.u
                    }
                    // Level meter: how well the row matches, rising like a VU meter on each key.
                    Rectangle {
                        anchors.right: parent.right
                        anchors.verticalCenter: parent.verticalCenter
                        width: 72 * launcher.u * row.level
                        height: 4 * launcher.u
                        color: row.sel ? launcher.accent : Qt.rgba(0xe0 / 255, 0xde / 255, 0xf4 / 255, 0.3)
                        Behavior on width {
                            enabled: !launcher.calm
                            NumberAnimation {
                                duration: 260
                                easing.type: Easing.OutBack
                                easing.overshoot: 1.8
                            }
                        }
                    }
                    MouseArea {
                        id: rowHover
                        anchors.fill: parent
                        hoverEnabled: true
                        cursorShape: Qt.PointingHandCursor
                        onClicked: if (row.entry) launcher.launch(row.entry)
                    }
                }
            }
        }

    }

    // The same fil as the feuille's: a trace on the way down, flat once the sheet is in place.
    SheetString {
        y: glass.y + launcher.sheetH - height / 2 - 2
        width: parent.width
        u: launcher.u
        accent: launcher.accent
        progress: 1 + launcher.drop / (launcher.sheetH + 8)
    }
}
