import Quickshell
import Quickshell.Io
import QtQuick
import NixInfo
import "Fuzzy.js" as Fuzzy

// The player's picker, like Snacks: one fuzzy search over a local index (artists, albums, songs,
// playlists), opened on a source: "all" (␣ff), "recent" (␣fg), "songs" (␣lg), "albums" (Ctrl+P).
// Insert mode on opening; Escape to normal mode (j k gg G, i or / back), Escape again closes.
// Enter plays, Ctrl+L opens in the library, Ctrl+A adds, Alt+Enter plays next, Tab marks.
Item {
    id: picker
    required property var now
    required property string accent
    property bool calm: false
    property string source: ""
    readonly property bool shown: source !== ""
    signal navigate(string page)
    signal openTarget(var target)
    signal jump(var entry)
    signal runKey(string seq)
    // From the deck: the buffers (␣fb) and the keymap (␣sk), already folded.
    property var buffers: []
    property var keymap: []

    readonly property color fg: "#" + NixInfo.palette.fg
    readonly property real u: height / 1200
    readonly property real thumbSize: 56 * u
    function dim(a) {
        return Qt.rgba(0xe0 / 255, 0xde / 255, 0xf4 / 255, a);
    }
    function clock(s) {
        s = Math.round(s || 0);
        return Math.floor(s / 60) + ":" + String(s % 60).padStart(2, "0");
    }

    visible: shown || page.opacity > 0
    onShownChanged: {
        if (!shown)
            return;
        query = "";
        insert = true;
        marked = ({});
        sel = 0;
        keys.forceActiveFocus();
        // Caches: no-ops while fresh (an hour).
        Quickshell.execDetached([NixInfo.nd, "index"]);
        artistsProc.running = true;
        listsProc.running = true;
        if (source === "recent" || source === "all")
            recentProc.running = true;
        match.restart();
    }
    signal closed
    function close() {
        closed();
    }

    // The index: files kept by platine-nd (songs, artists) and the follower (albums).
    function fold(list, kind, extra) {
        return (list || []).map(x => Object.assign({ kind, hay: [x.name, x.artist, x.album].filter(v => v).map(Fuzzy.fold) }, x, extra || {}));
    }
    function parse(text) {
        try {
            return JSON.parse(text);
        } catch (e) {
            return [];
        }
    }
    FileView {
        id: albumsFile
        path: NixInfo.runtime + "/albums.json"
        watchChanges: true
        onFileChanged: reload()
        onLoaded: picker.albums = picker.fold(picker.parse(text()), "album")
    }
    FileView {
        id: songsFile
        path: NixInfo.runtime + "/songs.json"
        watchChanges: true
        onFileChanged: reload()
        onLoaded: picker.songs = picker.fold(picker.parse(text()), "song")
    }
    property var artists: []
    property var lists: []
    property var recent: []
    Process {
        id: artistsProc
        command: [NixInfo.nd, "artists"]
        stdout: StdioCollector {
            onStreamFinished: picker.artists = picker.fold(picker.parse(text), "artist")
        }
    }
    Process {
        id: listsProc
        command: [NixInfo.nd, "playlists"]
        stdout: StdioCollector {
            onStreamFinished: picker.lists = picker.fold(picker.parse(text), "playlist")
        }
    }
    Process {
        id: recentProc
        command: [NixInfo.nd, "albums", "recent"]
        stdout: StdioCollector {
            onStreamFinished: {
                picker.recent = picker.fold(picker.parse(text), "album");
                match.restart();
            }
        }
    }
    property var albums: []
    property var songs: []
    readonly property var pool: ({
            all: artists.concat(albums, lists, songs),
            recent: recent,
            songs: songs,
            albums: albums,
            buffers: buffers,
            keys: keymap
        })[source] || []
    onPoolChanged: match.restart()

    property string query: ""
    property bool insert: true
    property var results: []
    property int sel: 0
    property var marked: ({})
    readonly property var item: results[sel] ?? null
    onQueryChanged: match.restart()
    Timer {
        id: match
        interval: 30
        onTriggered: {
            // Nothing typed yet on the whole index: the albums played lately rather than the alphabet.
            const idle = picker.source === "all" && !picker.query.trim() && picker.recent.length > 0;
            picker.results = idle ? picker.recent : Fuzzy.rank(picker.pool, picker.query, 80);
            picker.sel = 0;
        }
    }

    // Actions run one after another: platine-nd keeps one queue mirror, two at once would race.
    property var todo: []
    function run(args) {
        todo = todo.concat([args]);
        if (!runner.running)
            runNext();
    }
    function runNext() {
        if (todo.length === 0)
            return;
        runner.command = [NixInfo.nd].concat(todo[0]);
        todo = todo.slice(1);
        runner.running = true;
    }
    Process {
        id: runner
        onExited: picker.runNext()
    }
    // The marked entries in the order shown, or the selected one.
    function chosen() {
        const m = results.filter(r => marked[r.kind + r.id]);
        return m.length ? m : (item ? [item] : []);
    }
    function act(how) {
        if (item && item.kind === "buffer") {
            close();
            return jump(item.entry);
        }
        if (item && item.kind === "key") {
            close();
            return runKey(item.seq);
        }
        const list = chosen().filter(r => r.kind !== "artist");
        if (how === "play" && item && item.kind === "artist" && list.length === 0)
            return open();
        if (list.length === 0)
            return;
        // Play next: each goes right after the current song, so the last one goes first.
        const order = how === "next" ? list.slice().reverse() : list;
        order.forEach((r, i) => {
            const mode = how === "play" ? (i === 0 ? "play" : "add") : how;
            if (r.kind === "album")
                run(["album", r.id].concat(mode === "play" ? [] : [mode]));
            else if (r.kind === "playlist")
                run(["playlist", r.id].concat(mode === "add" ? ["add"] : []));
            else if (mode === "play" && r.albumId)
                run(["album", r.albumId, "at", r.id]);
            else
                run([mode, r.id]);
        });
        if (how === "play") {
            close();
            navigate("playing");
        } else
            marked = ({});
    }
    function open() {
        const r = item;
        if (!r || r.kind === "playlist")
            return;
        openTarget({
            artist: r.kind === "artist" ? r.name : r.artist,
            artistId: r.kind === "artist" ? r.id : r.artistId,
            album: r.kind === "album" ? r.id : (r.albumId || ""),
            song: r.kind === "song" ? r.id : ""
        });
        close();
    }
    // The command line's :play, :add, :next: the best match over the whole index.
    // The command line completes from the index too: artists are only asked on opening.
    function loadArtists() {
        if (artists.length === 0)
            artistsProc.running = true;
    }
    function runQuery(q, how) {
        runItem(Fuzzy.rank(artists.concat(albums, songs), q, 1)[0], how);
    }
    function runItem(r, how) {
        if (!r)
            return;
        marked = ({});
        results = [r];
        sel = 0;
        act(how);
    }
    function move(d) {
        sel = Math.max(0, Math.min(results.length - 1, sel + d));
    }

    Item {
        id: page
        anchors.fill: parent
        opacity: picker.shown ? 1 : 0
        Behavior on opacity {
            NumberAnimation {
                duration: picker.calm ? 0 : 140
            }
        }

        Item {
            id: keys
            property bool g: false
            Keys.onPressed: event => {
                const k = event.key, ctrl = event.modifiers & Qt.ControlModifier, alt = event.modifiers & Qt.AltModifier;
                const enter = k === Qt.Key_Return || k === Qt.Key_Enter;
                const wasG = keys.g;
                keys.g = false;
                // Both modes.
                if (enter && alt)
                    picker.act("next");
                else if (enter)
                    picker.act("play");
                else if (ctrl && k === Qt.Key_L)
                    picker.open();
                else if (ctrl && k === Qt.Key_A)
                    picker.act("add");
                else if (k === Qt.Key_Tab && picker.item) {
                    const m = Object.assign({}, picker.marked), id = picker.item.kind + picker.item.id;
                    m[id] = !m[id];
                    picker.marked = m;
                    picker.move(1);
                } else if (k === Qt.Key_Down || (ctrl && (k === Qt.Key_J || k === Qt.Key_N)))
                    picker.move(1);
                else if (k === Qt.Key_Up || (ctrl && (k === Qt.Key_K || k === Qt.Key_P)))
                    picker.move(-1);
                else if (ctrl && k === Qt.Key_D)
                    picker.move(10);
                else if (ctrl && k === Qt.Key_U && !picker.insert)
                    picker.move(-10);
                else if (k === Qt.Key_Escape) {
                    if (picker.insert)
                        picker.insert = false;
                    else
                        picker.close();
                }
                // Insert mode: the query.
                else if (picker.insert) {
                    if (k === Qt.Key_Backspace)
                        picker.query = picker.query.slice(0, -1);
                    else if (ctrl && k === Qt.Key_W)
                        picker.query = picker.query.replace(/\S*\s*$/, "");
                    else if (ctrl && k === Qt.Key_U)
                        picker.query = "";
                    else if (!ctrl && !alt && event.text.length > 0 && event.text >= " ")
                        picker.query = (picker.query + event.text).slice(0, 100);
                    else
                        return;
                }
                // Normal mode: moves.
                else if (event.text === "j")
                    picker.move(1);
                else if (event.text === "k")
                    picker.move(-1);
                else if (event.text === "G")
                    picker.sel = Math.max(0, picker.results.length - 1);
                else if (event.text === "g") {
                    if (wasG)
                        picker.sel = 0;
                    else
                        keys.g = true;
                } else if (event.text === "i" || event.text === "/" || event.text === "a")
                    picker.insert = true;
                else if (event.text === "q")
                    picker.close();
                else if (event.text === "l")
                    picker.open();
                else
                    return;
                event.accepted = true;
            }
        }

        Rectangle {
            anchors.fill: parent
            color: "#" + NixInfo.palette.bg0
            opacity: 0.96
        }

        // The prompt: source, the query in large type and a caret (block in normal mode).
        PlainText {
            x: 110 * picker.u
            y: 70 * picker.u
            text: ({ all: "tout", recent: "récents", songs: "titres", albums: "albums", buffers: "buffers", keys: "raccourcis" })[picker.source] || ""
            color: picker.dim(0.8)
            font.family: "Hanken Grotesk"
            font.weight: Font.Bold
            font.pixelSize: 14 * picker.u
            font.letterSpacing: 3 * picker.u
            font.capitalization: Font.AllUppercase
        }
        Row {
            x: 106 * picker.u
            y: 100 * picker.u
            spacing: 6 * picker.u
            PlainText {
                text: picker.query
                color: picker.fg
                font.family: "Hanken Grotesk"
                font.weight: Font.Black
                font.pixelSize: 56 * picker.u
                font.letterSpacing: -1.5 * picker.u
            }
            Rectangle {
                anchors.verticalCenter: parent.verticalCenter
                width: picker.insert ? 6 * picker.u : 28 * picker.u
                height: 48 * picker.u
                color: picker.accent
                opacity: picker.insert ? 1 : 0.6
            }
        }

        ListView {
            id: list
            x: 110 * picker.u
            y: 200 * picker.u
            width: parent.width * 0.5 - x
            height: parent.height - y - 110 * picker.u
            clip: true
            interactive: false
            model: picker.results
            currentIndex: picker.sel
            highlightRangeMode: ListView.ApplyRange
            preferredHighlightBegin: height * 0.2
            preferredHighlightEnd: height * 0.8
            highlightMoveDuration: picker.calm ? 0 : 120
            highlight: Item {}
            delegate: Item {
                id: row
                required property var modelData
                required property int index
                readonly property bool isSel: index === picker.sel
                readonly property bool isMarked: !!picker.marked[modelData.kind + modelData.id]
                width: list.width
                height: picker.thumbSize + 14 * picker.u
                Rectangle {
                    anchors.fill: parent
                    visible: row.isSel
                    color: picker.dim(0.05)
                }
                Rectangle {
                    visible: row.isSel
                    anchors.verticalCenter: parent.verticalCenter
                    width: 4 * picker.u
                    height: picker.thumbSize * 0.6
                    color: picker.accent
                }
                // Relative line numbers, the current one absolute.
                PlainText {
                    x: 12 * picker.u
                    width: 40 * picker.u
                    anchors.verticalCenter: parent.verticalCenter
                    horizontalAlignment: Text.AlignRight
                    text: row.isSel ? String(row.index + 1) : String(Math.abs(row.index - picker.sel))
                    color: row.isSel ? picker.accent : picker.dim(0.3)
                    font.family: "IBM Plex Mono"
                    font.pixelSize: 13 * picker.u
                }
                PlainText {
                    x: 62 * picker.u
                    width: 70 * picker.u
                    anchors.verticalCenter: parent.verticalCenter
                    text: row.isMarked ? "●" : ({ artist: "artiste", album: "album", song: "titre", playlist: "liste", buffer: "buffer", key: "touche" })[row.modelData.kind]
                    color: row.isMarked ? picker.accent : picker.dim(0.35)
                    font.family: "Hanken Grotesk"
                    font.weight: Font.Bold
                    font.pixelSize: 11 * picker.u
                    font.letterSpacing: 2 * picker.u
                    font.capitalization: Font.AllUppercase
                }
                Sleeve {
                    id: art
                    x: 140 * picker.u
                    anchors.verticalCenter: parent.verticalCenter
                    width: picker.thumbSize
                    height: picker.thumbSize
                    visible: row.modelData.kind === "album" || row.modelData.kind === "song"
                    readonly property string albumId: row.modelData.kind === "album" ? row.modelData.id : (row.modelData.albumId || "")
                    name: row.modelData.album || row.modelData.name
                    source: albumId && picker.ready[albumId] ? "file://" + NixInfo.runtime + "/thumbs/" + albumId + ".img" : ""
                    opacity: row.isSel ? 1 : 0.7
                    Component.onCompleted: picker.want(albumId)
                }
                Column {
                    x: art.x + picker.thumbSize + 20 * picker.u
                    width: parent.width - x
                    anchors.verticalCenter: parent.verticalCenter
                    PlainText {
                        width: parent.width
                        text: row.modelData.name
                        color: row.isSel ? picker.fg : picker.dim(0.65)
                        font.family: "Hanken Grotesk"
                        font.weight: Font.Bold
                        font.pixelSize: 22 * picker.u
                    }
                    PlainText {
                        width: parent.width
                        visible: text !== ""
                        text: {
                            const r = row.modelData;
                            if (r.kind === "album")
                                return [r.artist, r.year || ""].filter(x => x).join("  ·  ");
                            if (r.kind === "song")
                                return [r.artist, r.album, picker.clock(r.duration)].filter(x => x).join("  ·  ");
                            return r.kind === "playlist" ? r.artist : "";
                        }
                        color: picker.dim(row.isSel ? 0.6 : 0.35)
                        font.family: "IBM Plex Serif"
                        font.italic: true
                        font.pixelSize: 15 * picker.u
                    }
                }
                MouseArea {
                    anchors.fill: parent
                    onClicked: picker.sel = row.index
                    onDoubleClicked: picker.act("play")
                }
            }
        }

        // Preview: the album's sleeve and songs, or an artist's albums.
        Item {
            id: preview
            x: parent.width * 0.55
            y: 200 * picker.u
            width: parent.width * 0.45 - 110 * picker.u
            height: list.height
            readonly property var r: picker.item
            readonly property string albumId: !r ? "" : r.kind === "album" ? r.id : (r.albumId || "")
            onAlbumIdChanged: tracksAsk.restart()
            Sleeve {
                id: big
                width: Math.min(parent.width, 360 * picker.u)
                height: width
                visible: preview.albumId !== ""
                name: preview.r ? (preview.r.album || preview.r.name) : ""
                source: preview.albumId && picker.ready[preview.albumId] ? "file://" + NixInfo.runtime + "/thumbs/" + preview.albumId + ".img" : ""
            }
            Column {
                y: big.visible ? big.height + 24 * picker.u : 0
                width: parent.width
                spacing: 4 * picker.u
                Repeater {
                    model: {
                        const r = preview.r;
                        if (!r)
                            return [];
                        if (r.kind === "artist")
                            return picker.albums.filter(a => a.artistId === r.id || a.artist === r.name).map(a => a.name + (a.year ? "  ·  " + a.year : ""));
                        return picker.tracks.slice(0, 18).map(t => (t.id === r.id ? "▸ " : "   ") + t.title);
                    }
                    PlainText {
                        required property string modelData
                        width: preview.width
                        text: modelData
                        color: modelData.startsWith("▸") ? picker.fg : picker.dim(0.5)
                        font.family: "IBM Plex Mono"
                        font.pixelSize: 14 * picker.u
                    }
                }
            }
        }
        PlainText {
            x: 110 * picker.u
            anchors.bottom: parent.bottom
            anchors.bottomMargin: 50 * picker.u
            text: (picker.insert ? "INSERT" : "NORMAL") + "   " + picker.results.length + "/" + picker.pool.length
                + "   entrée jouer  ·  alt entrée ensuite  ·  ctrl a ajouter  ·  ctrl l ouvrir  ·  tab marquer"
            color: picker.dim(0.4)
            font.family: "IBM Plex Mono"
            font.pixelSize: 14 * picker.u
        }
    }

    // The previewed album's songs.
    property var tracks: []
    Timer {
        id: tracksAsk
        interval: 150
        onTriggered: {
            picker.tracks = [];
            if (!preview.albumId)
                return;
            picker.want(preview.albumId);
            tracksProc.running = false;
            tracksProc.command = [NixInfo.nd, "songs", preview.albumId];
            tracksProc.running = true;
        }
    }
    Process {
        id: tracksProc
        stdout: StdioCollector {
            onStreamFinished: picker.tracks = picker.parse(text)
        }
    }

    // Thumbnails, from the shared cache (platine-nd thumbs prints each one ready).
    // shortcut: third copy of this fetcher (Home, Library), move it to a shared component if a fourth appears.
    property var ready: ({})
    property var wanted: []
    function want(id) {
        if (!id || ready[id] || wanted.indexOf(id) >= 0)
            return;
        wanted = wanted.concat([id]);
        fetch.restart();
    }
    Timer {
        id: fetch
        interval: 30
        onTriggered: if (picker.wanted.length > 0 && !thumbs.running) {
            thumbs.command = [NixInfo.nd, "thumbs"].concat(picker.wanted.slice(0, 60));
            picker.wanted = picker.wanted.slice(60);
            thumbs.running = true;
        }
    }
    Process {
        id: thumbs
        stdout: SplitParser {
            onRead: id => {
                const r = Object.assign({}, picker.ready);
                r[id] = true;
                picker.ready = r;
            }
        }
        onExited: fetch.restart()
    }
}
