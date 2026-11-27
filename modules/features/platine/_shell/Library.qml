import Quickshell
import Quickshell.Io
import QtQuick
import NixInfo

// The library (gb), as oil: a tree browsed one directory at a time, / (artists), /artist (albums),
// /artist/album (songs), with a preview of the entry under the cursor.
//   l in (Enter: in on an artist, plays an album or a song), h or - up, j/k move, g/G ends, Ctrl+D/U half a page, / filter the column (Escape clears),
//   Enter play (a song: the album from it), a add to the queue, n play next, * star, Escape close.
// Data comes from platine-nd as cleaned JSON (no URL, no token).
Item {
    id: lib
    required property var now
    required property string accent
    property bool calm: false
    // The lock's player mode: nothing is written to Navidrome (no star).
    property bool readOnly: false
    // Changing directory slides the listing in from the side it comes from (l: right, h or -: left).
    property int lastCol: 0
    property real slideX: 0
    property real slideFade: 1
    onColChanged: {
        if (calm) {
            lastCol = col;
            return;
        }
        slideIn.dir = col > lastCol ? 1 : -1;
        lastCol = col;
        slideIn.restart();
    }
    ParallelAnimation {
        id: slideIn
        property int dir: 1
        NumberAnimation { target: lib; property: "slideX"; from: slideIn.dir * 60 * lib.u; to: 0; duration: 220; easing.type: Easing.OutCubic }
        NumberAnimation { target: lib; property: "slideFade"; from: 0.15; to: 1; duration: 220; easing.type: Easing.OutCubic }
    }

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
        // A directory asked for by level (the jumplist): the root stops here.
        if (target.level === 0) {
            seekNow = false;
            return;
        }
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
        if (target.level === 1) {
            seekNow = false;
            return;
        }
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
    // For the deck: gg, - (oil: songs, albums, artists), the jumplist and the statusline.
    function goTop() {
        setSel(col, 0);
    }
    function step(n) {
        setSel(col, sel[col] + n);
    }
    // oil: the library is a tree, one directory shown at a time: / (artists), /artist (albums),
    // /artist/album (songs). l or Enter goes in, h or - goes up; each directory is a buffer.
    // from: where the cursor was in the directory just left, for its buffer.
    signal entered(var from)
    function up() {
        if (col === 0)
            return false;
        const from = where();
        col = col - 1;
        entered(from);
        return true;
    }
    function down() {
        if (col === 2)
            return play();
        if (!(col === 0 ? artist : album))
            return;
        const from = where();
        col = col + 1;
        filtering = false;
        entered(from);
    }
    function where() {
        return artist ? { artist: artist.name, artistId: artist.id, album: album ? album.id : "", albumName: album ? album.name : "", song: "", level: col } : null;
    }
    readonly property string path: "/" + [col > 0 && artist ? artist.name : "", col > 1 && album ? album.name : ""].filter(x => x).join("/")
    readonly property string status: filtering ? "/" + filters[col] : (sel[col] + 1) + "/" + list(col).length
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
            down();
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
        if (readOnly)
            return;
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
                else if (k === Qt.Key_Slash)
                    lib.filtering = true;
                else if (k === Qt.Key_H || k === Qt.Key_Left)
                    lib.up();
                else if (k === Qt.Key_L || k === Qt.Key_Right)
                    lib.down();
                else if (ctrl && k === Qt.Key_D)
                    lib.setSel(lib.col, i + half);
                else if (ctrl && k === Qt.Key_U)
                    lib.setSel(lib.col, i - half);
                else if (k === Qt.Key_J || k === Qt.Key_Down)
                    lib.setSel(lib.col, i + 1);
                else if (k === Qt.Key_K || k === Qt.Key_Up)
                    lib.setSel(lib.col, i - 1);
                else if (k === Qt.Key_G && shift)
                    lib.setSel(lib.col, n - 1);
                else if (k === Qt.Key_Return || k === Qt.Key_Enter)
                    lib.play();
                else if (k === Qt.Key_A)
                    lib.add();
                else if (k === Qt.Key_N)
                    lib.next();
                else if (k === Qt.Key_Asterisk)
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


        // The directory, as oil shows it: its path, its entries with relative numbers, ~ below.
        PlainText {
            x: 110 * lib.u
            y: 100 * lib.u
            text: lib.path + (lib.filters[lib.col] ? "    /" + lib.filters[lib.col] : "")
            color: lib.dim(0.75)
            font.family: lib.mono
            font.pixelSize: 16 * lib.u
        }
        ListView {
            id: listView
            x: 110 * lib.u
            y: 150 * lib.u
            transform: Translate { x: lib.slideX }
            opacity: lib.slideFade
            width: parent.width * 0.5 - x
            height: parent.height - y - 140 * lib.u
            clip: true
            model: lib.list(lib.col)
            currentIndex: lib.sel[lib.col]
            highlightRangeMode: ListView.ApplyRange
            preferredHighlightBegin: height / 3
            preferredHighlightEnd: height / 3 + lib.rowH
            highlightMoveDuration: lib.calm ? 0 : 160
            highlight: Item {}
            readonly property real itemH: lib.col === 1 ? 76 * lib.u : lib.rowH
            footer: Column {
                Repeater {
                    model: Math.max(0, Math.floor((listView.height - listView.count * listView.itemH) / lib.rowH))
                    PlainText {
                        required property int index
                        height: lib.rowH
                        verticalAlignment: Text.AlignVCenter
                        text: "~"
                        color: lib.dim(0.2)
                        font.family: lib.mono
                        font.pixelSize: 16 * lib.u
                    }
                }
            }
            delegate: Item {
                id: row
                required property var modelData
                required property int index
                readonly property bool sel: index === lib.sel[lib.col]
                readonly property bool playing: lib.col === 2 ? modelData.id === lib.now.song_id : lib.col === 1 ? modelData.id === lib.now.album_id : modelData.name === lib.now.artist
                width: listView.width
                height: listView.itemH
                // The cursor line: a lighter band and a piece of fil.
                Rectangle {
                    visible: row.sel
                    anchors.fill: parent
                    color: lib.dim(0.05)
                }
                Rectangle {
                    visible: row.sel
                    anchors.verticalCenter: parent.verticalCenter
                    width: 4 * lib.u
                    height: row.height * 0.5
                    color: lib.accent
                }
                // relativenumber: the cursor line absolute.
                PlainText {
                    x: 10 * lib.u
                    width: 40 * lib.u
                    anchors.verticalCenter: parent.verticalCenter
                    horizontalAlignment: Text.AlignRight
                    text: row.sel ? String(row.index + 1) : String(Math.abs(row.index - lib.sel[lib.col]))
                    color: row.sel ? lib.accent : lib.dim(0.3)
                    font.family: lib.mono
                    font.pixelSize: 15 * lib.u
                }
                Sleeve {
                    id: thumb
                    x: 66 * lib.u
                    visible: lib.col === 1
                    width: 60 * lib.u
                    height: width
                    anchors.verticalCenter: parent.verticalCenter
                    source: lib.col === 1 ? lib.thumb(row.modelData.id) : ""
                    sourceSize: Qt.size(120, 120)
                    name: row.modelData.name
                    Component.onCompleted: if (lib.col === 1) lib.want(row.modelData.id)
                }
                Column {
                    x: lib.col === 1 ? 144 * lib.u : 66 * lib.u
                    anchors.verticalCenter: parent.verticalCenter
                    width: parent.width - x - 90 * lib.u
                    PlainText {
                        width: parent.width
                        // Directories end in /, as in oil.
                        text: (lib.col === 2 ? row.modelData.title : row.modelData.name) + (lib.col < 2 ? "/" : "")
                        color: row.sel ? lib.fg : row.playing ? lib.dim(0.8) : lib.dim(0.5)
                        font.family: lib.sans
                        font.weight: Font.Bold
                        font.pixelSize: 24 * lib.u
                    }
                    PlainText {
                        width: parent.width
                        visible: lib.col === 1
                        text: lib.col === 1 ? [row.modelData.year || "", row.modelData.songs + " morceaux"].filter(x => x).join("  ·  ") : ""
                        color: lib.dim(row.sel ? 0.6 : 0.35)
                        font.family: lib.serif
                        font.italic: true
                        font.pixelSize: 15 * lib.u
                    }
                }
                PlainText {
                    visible: lib.col !== 1
                    anchors.right: parent.right
                    anchors.rightMargin: 12 * lib.u
                    anchors.verticalCenter: parent.verticalCenter
                    text: lib.col === 0 ? String(row.modelData.albums) : lib.col === 2 ? lib.clock(row.modelData.duration) : ""
                    color: lib.dim(row.sel ? 0.6 : 0.3)
                    font.family: lib.mono
                    font.pixelSize: 15 * lib.u
                }
                MouseArea {
                    anchors.fill: parent
                    onClicked: lib.setSel(lib.col, row.index)
                    onDoubleClicked: lib.down()
                }
            }
        }

        // Preview of the entry under the cursor: an artist's albums, an album's cover and songs.
        Item {
            id: preview
            transform: Translate { x: lib.slideX * 0.5 }
            opacity: lib.slideFade
            x: parent.width * 0.55
            y: 100 * lib.u
            width: parent.width * 0.45 - 110 * lib.u
            height: parent.height - y - 140 * lib.u
            readonly property bool albumsReady: lib.artist !== null && lib.albumsOf === lib.artist.id
            readonly property bool songsReady: lib.album !== null && lib.songsOf === lib.album.id
            // An artist: its albums, sleeves in a grid.
            Flow {
                visible: lib.col === 0
                width: parent.width
                spacing: 16 * lib.u
                Repeater {
                    model: lib.col === 0 && preview.albumsReady ? lib.albums.slice(0, 12) : []
                    Column {
                        required property var modelData
                        width: 150 * lib.u
                        spacing: 6 * lib.u
                        Sleeve {
                            width: parent.width
                            height: width
                            source: lib.thumb(modelData.id)
                            sourceSize: Qt.size(300, 300)
                            name: modelData.name
                            Component.onCompleted: lib.want(modelData.id)
                        }
                        PlainText {
                            width: parent.width
                            text: modelData.name
                            color: lib.dim(0.6)
                            font.family: lib.sans
                            font.weight: Font.Bold
                            font.pixelSize: 15 * lib.u
                        }
                    }
                }
            }
            // An album (or a song of it): the cover, its title, its songs.
            Sleeve {
                id: bigCover
                visible: lib.col > 0 && lib.album !== null
                width: Math.min(parent.width * 0.45, 290 * lib.u)
                height: width
                name: lib.album ? lib.album.name : ""
                source: lib.album ? lib.thumb(lib.album.id) : ""
                sourceSize: Qt.size(600, 600)
            }
            Column {
                visible: bigCover.visible
                x: bigCover.width + 30 * lib.u
                y: 10 * lib.u
                width: parent.width - x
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
                    color: lib.dim(0.6)
                    font.family: lib.serif
                    font.italic: true
                    font.pixelSize: 20 * lib.u
                }
            }
            Column {
                visible: lib.col === 1
                y: bigCover.height + 30 * lib.u
                width: parent.width
                spacing: 4 * lib.u
                Repeater {
                    model: lib.col === 1 && preview.songsReady ? lib.songs.slice(0, 20) : []
                    PlainText {
                        required property var modelData
                        width: preview.width
                        text: String(modelData.track || "").padStart(2, " ") + "  " + modelData.title
                        color: modelData.id === lib.now.song_id ? lib.fg : lib.dim(0.5)
                        font.family: lib.mono
                        font.pixelSize: 15 * lib.u
                    }
                }
            }
        }
        Connections {
            target: lib
            function onAlbumChanged() {
                if (lib.album)
                    lib.want(lib.album.id);
            }
        }
    }
}
