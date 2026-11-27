import Quickshell
import Quickshell.Io
import Quickshell.Wayland
import QtQuick
import NixInfo

// The library (Super+M): artists | albums | songs, all on the keyboard. The selected album's cover
// stands large above its songs, the albums carry thumbnails: one finds an album by its sleeve.
//   h/l columns, j/k move, g/G ends, Ctrl+D/U half a page, / filter the column (Escape clears),
//   Enter play (a song: the album from it), a add to the queue, n play next, s star, Escape close.
// Data comes from platine-nd as cleaned JSON (no URL, no token).
PanelWindow {
    id: lib
    required property var now
    required property string accent
    property bool calm: false

    readonly property color fg: "#" + NixInfo.palette.fg
    readonly property string sans: "Hanken Grotesk"
    readonly property string serif: "IBM Plex Serif"
    readonly property string mono: "IBM Plex Mono"
    readonly property real u: height / 1200
    readonly property real rowH: 46 * u
    function dim(a) {
        return Qt.rgba(0xe0 / 255, 0xde / 255, 0xf4 / 255, a);
    }
    function clock(s) {
        s = Math.max(0, Math.floor(s));
        return Math.floor(s / 60) + ":" + String(s % 60).padStart(2, "0");
    }

    property bool shown: false
    signal navigate(string page)
    WlrLayershell.layer: WlrLayer.Overlay
    WlrLayershell.namespace: "platine-library"
    WlrLayershell.keyboardFocus: shown ? WlrKeyboardFocus.Exclusive : WlrKeyboardFocus.None
    exclusionMode: ExclusionMode.Ignore
    anchors {
        top: true
        bottom: true
        left: true
        right: true
    }
    color: "transparent"
    visible: shown || page.opacity > 0
    // Opening lands on what is playing: its artist, its album, its song (each column as its data
    // arrives); filters are cleared.
    property bool seekNow: false
    // Where to land: what plays (default) or an album asked for (openAlbum, from the home).
    property var target: ({})
    function openAlbum(a) {
        openTarget({ artist: a.artist, artistId: a.artistId, album: a.id, song: "" });
    }
    // Any place: an artist, its album, a song of it (from the home or the search).
    function openTarget(t) {
        target = t;
        filters = ["", "", ""];
        seekNow = true;
        if (artists.length > 0)
            placeArtist();
    }
    function placeArtist() {
        if (!seekNow)
            return;
        const i = artists.findIndex(a => (target.artistId && a.id === target.artistId) || a.name === target.artist);
        if (i < 0) {
            seekNow = false;
            return;
        }
        col = 0;
        setSel(0, i);
        Qt.callLater(placeLoaded);
    }
    // When the playing artist's albums or album's songs are already loaded, nothing reloads:
    // place them from what is there.
    function placeLoaded() {
        if (!seekNow || !artist || artist.id !== albumsOf)
            return;
        setSel(1, Math.max(0, albums.findIndex(a => a.id === target.album)));
        if (!target.song)
            col = 1;
        if (album && album.id === songsOf) {
            const i = songs.findIndex(s => s.id === target.song);
            if (i >= 0) {
                setSel(2, i);
                col = 2;
            }
            seekNow = false;
        }
    }
    onShownChanged: if (!shown) seekNow = false; else {
        filters = ["", "", ""];
        filtering = false;
        // What plays, unless an album was just asked for (openAlbum, from the home).
        if (!seekNow) {
            target = { artist: now.artist, artistId: "", album: now.album_id, song: now.song_id };
            seekNow = !!now.song_id;
        }
        if (artists.length > 0)
            placeArtist();
        keys.forceActiveFocus();
        if (!prefetchAll.running && Object.keys(ready).length === 0)
            prefetchAll.running = true;
        if (artists.length === 0)
            load(artistsProc, ["artists"]);
    }


    // ---------- data ----------
    property var artists: []
    property var albums: []
    property var songs: []
    property string albumsOf: ""
    property string songsOf: ""
    function load(proc, args) {
        proc.running = false;
        proc.command = [NixInfo.nd].concat(args);
        proc.running = true;
    }
    function parse(text) {
        try {
            return JSON.parse(text);
        } catch (e) {
            return [];
        }
    }
    Process {
        id: artistsProc
        stdout: StdioCollector {
            onStreamFinished: {
                lib.artists = lib.parse(text);
                lib.placeArtist();
            }
        }
    }
    Process {
        id: albumsProc
        stdout: StdioCollector {
            onStreamFinished: {
                lib.albums = lib.parse(text);
                if (lib.seekNow)
                    Qt.callLater(lib.placeLoaded);
            }
        }
    }
    Process {
        id: songsProc
        stdout: StdioCollector {
            onStreamFinished: {
                lib.songs = lib.parse(text);
                if (lib.seekNow) {
                    const i = lib.songs.findIndex(s => s.id === lib.target.song);
                    if (i >= 0) {
                        lib.setSel(2, i);
                        lib.col = 2;
                    }
                    lib.seekNow = false;
                }
            }
        }
    }
    function nd(args) {
        Quickshell.execDetached([NixInfo.nd].concat(args));
    }

    // Thumbnails: ready[id] once the file is in the cache. Images load only then (no error loop);
    // wanted ids are fetched in batches, six downloads at a time, by a single process.
    property var ready: ({})
    property var wanted: []
    function want(id) {
        if (!id || ready[id] || wanted.indexOf(id) >= 0)
            return;
        wanted = wanted.concat([id]);
        if (!thumbsProc.running)
            fetchWanted.restart();
    }
    function thumb(id) {
        return ready[id] ? "file://" + NixInfo.runtime + "/thumbs/" + id + ".img" : "";
    }
    Timer {
        id: fetchWanted
        interval: 30
        onTriggered: if (lib.wanted.length > 0 && !thumbsProc.running) {
            thumbsProc.command = [NixInfo.nd, "thumbs"].concat(lib.wanted.slice(0, 60));
            lib.wanted = lib.wanted.slice(60);
            thumbsProc.running = true;
        }
    }
    Process {
        id: thumbsProc
        stdout: SplitParser {
            onRead: id => {
                const r = Object.assign({}, lib.ready);
                r[id] = true;
                lib.ready = r;
            }
        }
        onExited: fetchWanted.restart()
    }
    // The whole library at first opening, in the background: browsing is then instant.
    Process {
        id: prefetchAll
        command: [NixInfo.nd, "thumbs", "all"]
        stdout: SplitParser {
            onRead: id => {
                const r = Object.assign({}, lib.ready);
                r[id] = true;
                lib.ready = r;
            }
        }
    }

    // ---------- columns ----------
    // 0 artists, 1 albums, 2 songs; each with its selection and its filter.
    property int col: 0
    property var sel: [0, 0, 0]
    property var filters: ["", "", ""]
    property bool filtering: false
    function matches(name, f) {
        return f === "" || name.toLowerCase().includes(f.toLowerCase());
    }
    readonly property var shownArtists: artists.filter(a => matches(a.name, filters[0]))
    readonly property var shownAlbums: albums.filter(a => matches(a.name, filters[1]))
    readonly property var shownSongs: songs.filter(s => matches(s.title, filters[2]))
    function list(c) {
        return [shownArtists, shownAlbums, shownSongs][c];
    }
    function setSel(c, i) {
        const s = sel.slice();
        s[c] = Math.max(0, Math.min(list(c).length - 1, i));
        sel = s;
    }
    function setFilter(c, f) {
        const fs = filters.slice();
        fs[c] = f;
        filters = fs;
        setSel(c, 0);
    }
    readonly property var artist: shownArtists[sel[0]] ?? null
    readonly property var album: shownAlbums[sel[1]] ?? null
    readonly property var song: shownSongs[sel[2]] ?? null
    // The next column follows the selection, after a short pause (j held down stays cheap).
    onArtistChanged: followArtist.restart()
    onAlbumChanged: followAlbum.restart()
    Timer {
        id: followArtist
        interval: 120
        onTriggered: if (lib.artist && lib.artist.id !== lib.albumsOf) {
            lib.albumsOf = lib.artist.id;
            lib.albums = [];
            lib.setFilter(1, "");
            lib.load(albumsProc, ["artist", lib.artist.id]);
        }
    }
    Timer {
        id: followAlbum
        interval: 120
        onTriggered: if (lib.album && lib.album.id !== lib.songsOf) {
            lib.songsOf = lib.album.id;
            lib.songs = [];
            lib.setFilter(2, "");
            lib.load(songsProc, ["songs", lib.album.id]);
        }
    }

    // ---------- actions ----------
    function play() {
        if (col === 2 && album && song) {
            // From the chosen song: its place in the full album, not in the filtered list.
            nd(["album", album.id, "from", String(Math.max(0, songs.findIndex(s => s.id === song.id)))]);
        } else if (col >= 1 && album)
            nd(["album", album.id]);
        else
            col = 1;
    }
    function add() {
        if (col === 2 && song)
            nd(["add", song.id]);
        else if (album)
            nd(["album", album.id, "add"]);
    }
    function next() {
        if (col === 2 && song)
            nd(["next", song.id]);
    }
    function star() {
        const target = col === 2 ? song : col === 1 ? album : artist;
        if (target)
            nd(["star", target.id]);
    }

    Item {
        id: page
        anchors.fill: parent
        opacity: lib.shown ? 1 : 0
        Behavior on opacity {
            NumberAnimation {
                duration: lib.calm ? 0 : 180
            }
        }

        Item {
            id: keys
            Keys.onPressed: event => {
                const k = event.key, ctrl = event.modifiers & Qt.ControlModifier, shift = event.modifiers & Qt.ShiftModifier;
                const n = lib.list(lib.col).length, i = lib.sel[lib.col], half = 8;
                if (lib.filtering) {
                    if (k === Qt.Key_Escape) {
                        lib.setFilter(lib.col, "");
                        lib.filtering = false;
                    } else if (k === Qt.Key_Return || k === Qt.Key_Enter)
                        lib.filtering = false;
                    else if (k === Qt.Key_Backspace)
                        lib.setFilter(lib.col, lib.filters[lib.col].slice(0, -1));
                    else if (event.text.length > 0 && event.text >= " " && !ctrl)
                        lib.setFilter(lib.col, (lib.filters[lib.col] + event.text).slice(0, 40));
                    else
                        return;
                } else if (k === Qt.Key_Escape)
                    lib.navigate("");
                else if (k === Qt.Key_Question)
                    lib.navigate("search");
                else if (k === Qt.Key_Tab || k === Qt.Key_3)
                    lib.navigate("playing");
                else if (k === Qt.Key_Backtab || k === Qt.Key_1)
                    lib.navigate("home");
                else if (k === Qt.Key_Slash)
                    lib.filtering = true;
                else if (k === Qt.Key_H || k === Qt.Key_Left)
                    lib.col = Math.max(0, lib.col - 1);
                else if (k === Qt.Key_L || k === Qt.Key_Right)
                    lib.col = Math.min(2, lib.col + 1);
                else if (ctrl && k === Qt.Key_D)
                    lib.setSel(lib.col, i + half);
                else if (ctrl && k === Qt.Key_U)
                    lib.setSel(lib.col, i - half);
                else if (k === Qt.Key_J || k === Qt.Key_Down)
                    lib.setSel(lib.col, i + 1);
                else if (k === Qt.Key_K || k === Qt.Key_Up)
                    lib.setSel(lib.col, i - 1);
                else if (k === Qt.Key_G)
                    lib.setSel(lib.col, shift ? n - 1 : 0);
                else if (k === Qt.Key_Return || k === Qt.Key_Enter)
                    lib.play();
                else if (k === Qt.Key_A)
                    lib.add();
                else if (k === Qt.Key_N)
                    lib.next();
                else if (k === Qt.Key_S)
                    lib.star();
                else
                    return;
                event.accepted = true;
            }
        }

        Backdrop {
            anchors.fill: parent
            cover: lib.now.cover || ""
            calm: lib.calm
            veilAlpha: 0.7
        }

        PlayerNav {
            anchors.right: parent.right
            anchors.rightMargin: 110 * lib.u
            y: 56 * lib.u
            u: lib.u
            current: "library"
        }
        // Help line at the bottom.
        PlainText {
            x: 110 * lib.u
            anchors.bottom: parent.bottom
            anchors.bottomMargin: 60 * lib.u
            text: lib.filtering ? "filtre  ·  entrée garder  ·  échap effacer" : "h j k l  ·  /  filtrer  ·  entrée  jouer  ·  a  ajouter  ·  n  ensuite  ·  s  favori  ·  tab  pages  ·  échap"
            color: lib.dim(0.35)
            font.family: lib.mono
            font.pixelSize: 15 * lib.u
        }

        Repeater {
            model: 3
            Item {
                id: column
                required property int index
                readonly property real colX: [110, 590, 1130][index] * lib.u
                readonly property real colW: [440, 500, 680][index] * lib.u
                readonly property bool isFocused: lib.col === index
                readonly property real listTop: index === 2 ? 470 * lib.u : 150 * lib.u
                x: colX
                width: colW
                height: parent.height

                PlainText {
                    y: (column.index === 2 ? 420 : 100) * lib.u
                    text: ["artistes", "albums", "morceaux"][column.index] + (lib.filters[column.index] ? "  ·  « " + lib.filters[column.index] + " »" : "")
                    color: column.isFocused ? lib.dim(0.75) : lib.dim(0.4)
                    font.family: lib.sans
                    font.weight: Font.Bold
                    font.pixelSize: 14 * lib.u
                    font.letterSpacing: 3 * lib.u
                    font.capitalization: Font.AllUppercase
                }
                ListView {
                    id: listView
                    y: column.listTop
                    width: column.colW
                    height: parent.height - column.listTop - 140 * lib.u
                    clip: true
                    model: lib.list(column.index)
                    currentIndex: lib.sel[column.index]
                    highlightRangeMode: ListView.ApplyRange
                    preferredHighlightBegin: height / 3
                    preferredHighlightEnd: height / 3 + lib.rowH
                    highlightMoveDuration: lib.calm ? 0 : 160
                    highlight: Item {}
                    delegate: Item {
                        id: row
                        required property var modelData
                        required property int index
                        readonly property bool sel: index === lib.sel[column.index]
                        readonly property bool playing: column.index === 2 ? modelData.id === lib.now.song_id : column.index === 1 ? modelData.id === lib.now.album_id : modelData.name === lib.now.artist
                        width: listView.width
                        height: column.index === 1 ? 76 * lib.u : lib.rowH
                        // The selection: a piece of fil in the focused column, white text elsewhere.
                        Rectangle {
                            visible: row.sel && column.isFocused
                            x: -26 * lib.u
                            anchors.verticalCenter: parent.verticalCenter
                            width: 14 * lib.u
                            height: 4 * lib.u
                            color: lib.accent
                        }
                        Sleeve {
                            id: thumb
                            visible: column.index === 1
                            width: 60 * lib.u
                            height: width
                            anchors.verticalCenter: parent.verticalCenter
                            source: column.index === 1 ? lib.thumb(row.modelData.id) : ""
                            sourceSize: Qt.size(120, 120)
                            name: row.modelData.name
                            Component.onCompleted: if (column.index === 1) lib.want(row.modelData.id)
                        }
                        // Artists and songs: one line, the name, the detail on the right in mono.
                        // Albums: the thumbnail, the name, the year and size below in italic.
                        PlainText {
                            visible: column.index === 2
                            width: 36 * lib.u
                            anchors.verticalCenter: parent.verticalCenter
                            text: column.index === 2 ? String(row.modelData.track || "") : ""
                            color: lib.dim(0.35)
                            font.family: lib.mono
                            font.pixelSize: 15 * lib.u
                        }
                        Column {
                            x: column.index === 1 ? 78 * lib.u : column.index === 2 ? 44 * lib.u : 0
                            anchors.verticalCenter: parent.verticalCenter
                            width: parent.width - x - (column.index === 1 ? 0 : 90 * lib.u)
                            PlainText {
                                width: parent.width
                                text: column.index === 2 ? row.modelData.title : row.modelData.name
                                elide: Text.ElideRight
                                color: row.sel ? lib.fg : row.playing ? lib.dim(0.8) : lib.dim(0.5)
                                font.family: lib.sans
                                font.weight: Font.Bold
                                font.pixelSize: 24 * lib.u
                            }
                            PlainText {
                                width: parent.width
                                visible: column.index === 1
                                text: column.index === 1 ? [row.modelData.year || "", row.modelData.songs + " morceaux"].filter(x => x).join("  ·  ") : ""
                                color: lib.dim(row.sel ? 0.6 : 0.35)
                                font.family: lib.serif
                                font.italic: true
                                font.pixelSize: 15 * lib.u
                            }
                        }
                        PlainText {
                            visible: column.index !== 1
                            anchors.right: parent.right
                            anchors.verticalCenter: parent.verticalCenter
                            text: column.index === 0 ? String(row.modelData.albums) : column.index === 2 ? lib.clock(row.modelData.duration) : ""
                            color: lib.dim(row.sel ? 0.6 : 0.3)
                            font.family: lib.mono
                            font.pixelSize: 15 * lib.u
                        }
                        MouseArea {
                            anchors.fill: parent
                            onClicked: {
                                lib.col = column.index;
                                lib.setSel(column.index, row.index);
                            }
                            onDoubleClicked: lib.play()
                        }
                    }
                }
            }
        }

        // The selected album's cover, large, above its songs: the eye finds the album by it.
        Sleeve {
            id: bigCover
            x: 1130 * lib.u
            y: 100 * lib.u
            width: 290 * lib.u
            height: width
            visible: lib.album !== null
            name: lib.album ? lib.album.name : ""
            // Through the registry: it follows the selection and appears as soon as the file is there.
            source: lib.album ? lib.thumb(lib.album.id) : ""
            sourceSize: Qt.size(600, 600)
        }
        Connections {
            target: lib
            function onAlbumChanged() {
                if (lib.album)
                    lib.want(lib.album.id);
            }
        }
        Column {
            x: 1450 * lib.u
            y: 110 * lib.u
            width: parent.width - x - 110 * lib.u
            spacing: 6 * lib.u
            PlainText {
                width: parent.width
                text: lib.album ? lib.album.name : ""
                wrapMode: Text.Wrap
                maximumLineCount: 3
                elide: Text.ElideRight
                color: lib.fg
                font.family: lib.sans
                font.weight: Font.Black
                font.pixelSize: 40 * lib.u
                lineHeight: 0.9
            }
            PlainText {
                width: parent.width
                text: [lib.artist ? lib.artist.name : "", lib.album && lib.album.year ? String(lib.album.year) : ""].filter(x => x).join("  ·  ")
                elide: Text.ElideRight
                color: lib.dim(0.6)
                font.family: lib.serif
                font.italic: true
                font.pixelSize: 20 * lib.u
            }
        }
    }
}
