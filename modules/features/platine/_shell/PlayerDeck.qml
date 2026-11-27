import Quickshell
import Quickshell.Io
import Quickshell.Services.Mpris
import QtQuick
import NixInfo
import "Player.js" as Player
import "Fuzzy.js" as Fuzzy

// The player as an nvim: pages and library places are buffers, with a jumplist, a bufferline at
// the top, a statusline at the bottom (the pending prefix shown there, as showcmd), a leader (Space) and a g prefix, and the
// picker over it all. Pages keep their own moves (hjkl, Enter…); keys they leave reach the deck.
// Hosted by the shell's player window (Super+P) and by the lock in player mode (Tab on the lock).
// page "" means the player was left (Escape, q); its host decides what that does.
Item {
    id: deck
    required property var now
    required property string accent
    property string veil
    property bool calm: false
    property bool autodj: false
    property string page: ""
    signal toggleAutodj
    // The lock's player mode: nothing is written to Navidrome or the autodj (no star,
    // playlist, autodj); the statusline says so for a moment.
    property bool readOnly: false
    property string notice: ""
    function write(f) {
        return a => {
            if (!readOnly)
                return f(a);
            notice = "verrouillé : lecture seule";
            noticeOff.restart();
        };
    }
    Timer {
        id: noticeOff
        interval: 2500
        onTriggered: deck.notice = ""
    }

    readonly property real u: height / 1200
    function dim(a) {
        return Qt.rgba(0xe0 / 255, 0xde / 255, 0xf4 / 255, a);
    }
    readonly property var pages: ["home", "library", "playing", "visual"]
    readonly property var labels: ({ home: "accueil", library: "bibliothèque", playing: "écoute", visual: "visuel" })
    readonly property var pageItem: ({ home: home, library: library, playing: music, visual: visual })[page] ?? null
    readonly property bool showing: home.visible || library.visible || music.visible || visual.visible || picker.visible

    // "search" (? on a page, or the IPC) opens the picker over the last page instead.
    property string lastPage: "home"
    property string prevPage: ""
    onPageChanged: {
        if (page === "search") {
            page = lastPage;
            openPicker("all");
            return;
        }
        if (prevPage === "library" && !restoring)
            syncLibrary();
        if (page !== "")
            lastPage = page;
        prevPage = page;
        // After the pages have reacted to the change (the library sets its target then).
        Qt.callLater(record);
    }

    // Jumplist: {page, target (library), name}. Ctrl+O back, Ctrl+I forward, Ctrl+6 the alternate.
    property var jumps: []
    property int jumpAt: -1
    property bool restoring: false
    property var pendingTarget: null
    // A library place is a directory: / (0), /artist (1), /artist/album (2).
    function level(t) {
        return t.level ?? (t.song ? 2 : 1);
    }
    function libName(t) {
        const l = level(t);
        return l === 0 ? "/" : "/" + t.artist + (l === 2 && t.albumName ? "/" + t.albumName : "");
    }
    function keyOf(e) {
        if (!e.target)
            return e.page;
        const l = level(e.target);
        return "library:" + (l > 0 ? (e.target.artistId || e.target.artist) : "") + ":" + (l > 1 ? e.target.album : "");
    }
    function record() {
        if (restoring || page === "")
            return;
        // Opening the library lands on what plays (its own onShownChanged sets that target).
        const t = page === "library" ? (pendingTarget || (library.seekNow ? library.target : library.where())) : null;
        pendingTarget = null;
        const e = { page, target: t, name: page === "library" ? (t ? libName(t) : "/") : labels[page] };
        if (jumps[jumpAt] && keyOf(jumps[jumpAt]) === keyOf(e))
            return;
        jumps = jumps.slice(0, jumpAt + 1).concat([e]).slice(-50);
        jumpAt = jumps.length - 1;
    }
    // The library entry follows where the cursor went before the page is left.
    function syncLibrary() {
        const e = jumps[jumpAt], w = library.where();
        if (!e || e.page !== "library" || !w)
            return;
        const j = jumps.slice();
        j[jumpAt] = { page: "library", target: w, name: libName(w) };
        jumps = j;
    }
    function restore(e) {
        restoring = true;
        if (e.target)
            library.openTarget(e.target);
        page = e.page;
        prevPage = page;
        restoring = false;
    }
    function jumpBy(d) {
        if (page === "library")
            syncLibrary();
        const i = jumpAt + d;
        if (i < 0 || i >= jumps.length)
            return;
        jumpAt = i;
        restore(jumps[i]);
    }
    function goTo(e) {
        if (e.target) {
            pendingTarget = e.target;
            library.openTarget(e.target);
        }
        if (page === e.page)
            record();
        else
            page = e.page;
    }
    function openLibrary(t) {
        if (page === "library")
            syncLibrary();
        goTo({ page: "library", target: t });
    }
    // Buffers: the places in the jumplist, once each, in the order first opened.
    readonly property var buffers: {
        const seen = {}, out = [];
        for (const e of jumps) {
            const k = keyOf(e);
            if (seen[k] === undefined) {
                seen[k] = out.length;
                out.push(e);
            } else
                out[seen[k]] = e;
        }
        return out.slice(-8);
    }
    readonly property string currentKey: jumps[jumpAt] ? keyOf(jumps[jumpAt]) : ""

    // oil's -: songs → albums → artists in the library; the other pages go up to it.
    function up() {
        if (page === "library")
            library.up();
        else if (page === "playing" && now.album_id)
            openLibrary({ artist: now.artist, artistId: "", album: now.album_id, song: "" });
        else if (page === "visual")
            page = "playing";
        else
            page = "library";
    }

    function player() {
        return Player.pick(Mpris.players.values);
    }
    function togglePlay() {
        const p = player();
        if (p && p.canTogglePlaying)
            p.togglePlaying();
    }
    function seekBy(s) {
        const p = player();
        if (p && p.canSeek)
            p.position = Math.max(0, Math.min(p.length - 1, p.position + s));
    }
    function cyclePage(d) {
        const i = Math.max(0, pages.indexOf(page));
        page = pages[(i + d + pages.length) % pages.length];
    }

    // The keymap: what which-key and ␣sk show. " " is the leader; direct keys have no prefix.
    readonly property var keymap: [
        { seq: "  ", desc: "lecture / pause", run: () => togglePlay() },
        { seq: " ff", desc: "chercher partout", run: () => openPicker("all") },
        { seq: " fg", desc: "albums récents", run: () => openPicker("recent") },
        { seq: " fb", desc: "buffers", run: () => openPicker("buffers") },
        { seq: " lg", desc: "titres", run: () => openPicker("songs") },
        { seq: " sk", desc: "raccourcis", run: () => openPicker("keys") },
        { seq: " q", desc: "la file", run: () => { page = "playing"; music.toggleQueue(); } },
        { seq: " a", desc: "autodj oui / non", run: write(() => toggleAutodj()) },
        { seq: " pl", desc: "ajouter à une playlist", run: write(() => { page = "playing"; music.openLists(); }) },
        { seq: "gg", desc: "début de la liste", run: () => pageItem && pageItem.goTop && pageItem.goTop() },
        { seq: "ga", desc: "accueil", run: () => page = "home" },
        { seq: "gb", desc: "bibliothèque", run: () => page = "library" },
        { seq: "ge", desc: "écoute", run: () => page = "playing" },
        { seq: "gv", desc: "visuel", run: () => page = "visual" },
        { seq: "gt", desc: "page suivante", run: () => cyclePage(1) },
        { seq: "gT", desc: "page précédente", run: () => cyclePage(-1) },
        { seq: "-", desc: "remonter (oil)", direct: true, run: () => up() },
        { seq: "]", desc: "morceau suivant", direct: true, run: () => { const p = player(); if (p && p.canGoNext) p.next(); } },
        { seq: "[", desc: "morceau précédent", direct: true, run: () => { const p = player(); if (p && p.canGoPrevious) p.previous(); } },
        { seq: ">", desc: "avancer de 10 s", direct: true, run: () => seekBy(10) },
        { seq: "<", desc: "reculer de 10 s", direct: true, run: () => seekBy(-10) },
        { seq: "*", desc: "favori", direct: true, run: write(() => page === "library" ? library.star() : music.toggleStar()) },
        { seq: "q", desc: "fermer", direct: true, run: () => page = "" },
        { seq: "^O", desc: "buffer précédent (jumplist)", direct: true, run: () => jumpBy(-1) },
        { seq: "^I", desc: "buffer suivant (jumplist)", direct: true, run: () => jumpBy(1) },
        { seq: "^6", desc: "buffer alterné", direct: true, run: () => jumpAt > 0 && goTo(jumps[jumpAt - 1]) },
        { seq: ":", desc: "ligne de commande", direct: true, run: () => cmdline.begin() },
        { seq: "^P", desc: "albums", direct: true, run: () => openPicker("albums") }
    ]
    function label(seq) {
        return seq.replace(/ /g, "␣").replace(/\^(.)/, "ctrl $1");
    }
    function run(seq) {
        const k = keymap.find(x => x.seq === seq);
        if (k)
            k.run();
    }
    Keys.onPressed: event => {
        const ctrl = event.modifiers & Qt.ControlModifier, t = event.text;
        // Space (leader), g, or a count (pages leave digits to the deck) start a sequence.
        if ((event.key === Qt.Key_Space && !event.modifiers) || (!ctrl && (t === "g" || /^[1-9]$/.test(t)))) {
            prefix.begin(event.key === Qt.Key_Space ? " " : t);
            event.accepted = true;
            return;
        }
        if (t === ":" && !ctrl) {
            cmdline.begin();
            event.accepted = true;
            return;
        }
        let seq = ctrl ? "" : t;
        if (ctrl && event.key === Qt.Key_O)
            seq = "^O";
        else if (ctrl && event.key === Qt.Key_I)
            seq = "^I";
        else if (ctrl && event.key === Qt.Key_6)
            seq = "^6";
        else if (ctrl && event.key === Qt.Key_P)
            seq = "^P";
        const k = keymap.find(x => x.direct && x.seq === seq);
        if (!k)
            return;
        k.run();
        event.accepted = true;
    }
    // A prefix (leader or g) takes the keyboard until its sequence ends, then gives it back.
    Item {
        id: prefix
        property var back: null
        property string seq: ""
        readonly property bool pending: seq !== ""
        function begin(first) {
            back = deck.Window.activeFocusItem;
            seq = first;
            forceActiveFocus();
            expire.restart();
        }
        function end() {
            expire.stop();
            seq = "";
            if (back)
                back.forceActiveFocus();
            back = null;
        }
        Timer {
            id: expire
            interval: 4000
            onTriggered: prefix.end()
        }
        Keys.onPressed: event => {
            event.accepted = true;
            if (event.key === Qt.Key_Escape)
                return prefix.end();
            // A count: digits, then a move (j k, arrows) or a line operator (dd, yy) on the queue.
            const counted = /^(\d+)(.*)$/.exec(prefix.seq);
            if (counted) {
                const n = parseInt(counted[1]), was = counted[2], t = event.text;
                const down = event.key === Qt.Key_Down || t === "j", up = event.key === Qt.Key_Up || t === "k";
                if (!t && !down && !up)
                    return; // Shift and other modifiers alone
                if (!was && /^\d$/.test(t)) {
                    prefix.seq += t;
                    return expire.restart();
                }
                if (!was && (t === "d" || t === "y")) {
                    prefix.seq += t;
                    return expire.restart();
                }
                prefix.end();
                const item = deck.pageItem;
                if ((down || up) && item && item.step)
                    item.step(down ? n : -n);
                else if (was === "d" && t === "d" && deck.page === "playing" && music.showQueue)
                    music.deleteLines(n);
                else if (was === "y" && t === "y" && deck.page === "playing" && music.showQueue)
                    music.yankLines(n);
                return;
            }
            const t = event.key === Qt.Key_Space ? " " : event.text;
            if (!t)
                return;
            const s = prefix.seq + t;
            const hit = deck.keymap.find(k => k.seq === s);
            if (hit) {
                prefix.end();
                hit.run();
            } else if (deck.keymap.some(k => !k.direct && k.seq.startsWith(s))) {
                prefix.seq = s;
                expire.restart();
            } else
                prefix.end();
        }
    }

    // The command line (:): a command and its argument, completed with Tab, history on ↑ ↓.
    // Arguments are text for the picker or platine-nd's argv, never for a shell.
    readonly property var commands: [
        { name: "q", desc: "fermer", run: a => page = "" },
        { name: "play", desc: "jouer <recherche>", run: a => picker.runQuery(a, "play") },
        { name: "add", desc: "ajouter <recherche> à la file", run: a => picker.runQuery(a, "add") },
        { name: "next", desc: "jouer <recherche> ensuite", run: a => picker.runQuery(a, "next") },
        { name: "autodj", desc: "autodj [on|off]", run: write(a => a === "on" || a === "off" ? nd(["autodj", a]) : toggleAutodj()) },
        { name: "fav", desc: "favori sur le morceau en cours", run: write(a => music.toggleStar()) },
        { name: "pl", desc: "ajouter le morceau à <playlist> (créée si absente)", run: write(a => a ? addToList(a) : (page = "playing", music.openLists())) },
        { name: "clear", desc: "vider la file après le morceau en cours", run: a => music.clearAfter() },
        { name: "vis", desc: "visuel <preset>", run: a => { page = "visual"; visual.pick(a); } },
        { name: "ls", desc: "buffers", run: a => openPicker("buffers") },
        { name: "help", desc: "raccourcis", run: a => openPicker("keys") }
    ]
    function nd(args) {
        Quickshell.execDetached([NixInfo.nd].concat(args));
    }
    property var history: []
    function resolve(word) {
        return commands.find(x => x.name === word) || commands.find(x => x.name.startsWith(word));
    }
    function execute(line) {
        const m = /^\s*(\S+)\s*(.*)$/.exec(line);
        const c = m ? resolve(m[1]) : null;
        if (!c)
            return;
        history = history.filter(h => h !== line).concat([line]).slice(-30);
        c.run(m[2].trim().slice(0, 100));
    }
    // The wildmenu: candidates for the command name (prefix first, then fuzzy on names and
    // descriptions), or for its argument: presets, on/off, playlists, the index for :play :add :next.
    // fill is the line once a candidate is chosen; item, a library entry to play as is.
    function complete(text) {
        const m = /^(\S*)(\s+)?(.*)$/.exec(text);
        const word = Fuzzy.fold(m[1]), arg = m[3] || "";
        if (!m[2]) {
            const items = commands.map(c => ({ kind: "cmd", c, hay: [c.name, Fuzzy.fold(c.desc)] }));
            const pre = items.filter(x => x.c.name.startsWith(word)).sort((a, b) => a.c.name.length - b.c.name.length);
            const fuzzy = word ? Fuzzy.rank(items, word, 12).filter(x => pre.indexOf(x) < 0) : [];
            return pre.concat(fuzzy).map(x => ({ key: x.c.name, desc: x.c.desc, fill: x.c.name + " " }));
        }
        const c = resolve(m[1]);
        if (!c)
            return [];
        const head = c.name + " ";
        if (c.name === "vis")
            return visual.presets.filter(p => p.name.includes(arg.toLowerCase())).map(p => ({ key: p.name, desc: "preset", fill: head + p.name }));
        if (c.name === "autodj")
            return ["on", "off"].filter(x => x.startsWith(arg)).map(x => ({ key: x, desc: x === "on" ? "activer" : "couper", fill: head + x }));
        if (c.name === "pl") {
            const found = (arg ? Fuzzy.rank(playlists, arg, 10) : playlists.slice(0, 10)).map(l => ({ key: l.name, desc: l.artist, fill: head + l.name }));
            const exists = playlists.some(l => Fuzzy.fold(l.name) === Fuzzy.fold(arg));
            return arg && !exists ? found.concat([{ key: arg, desc: "nouvelle playlist", fill: head + arg }]) : found;
        }
        if (["play", "add", "next"].indexOf(c.name) >= 0 && arg) {
            const kinds = { artist: "artiste", album: "album", song: "titre" };
            return Fuzzy.rank(picker.artists.concat(picker.albums, picker.songs), arg, 10).map(r => ({
                key: r.name, desc: [kinds[r.kind], r.artist].filter(x => x).join("  ·  "), fill: head + r.name, item: r, how: c.name
            }));
        }
        return [];
    }
    // :pl name: the playlist of that name, or a new one.
    property var playlists: []
    Process {
        id: playlistsProc
        command: [NixInfo.nd, "playlists"]
        stdout: StdioCollector {
            onStreamFinished: {
                try {
                    deck.playlists = JSON.parse(text).map(l => Object.assign({ kind: "playlist", hay: [Fuzzy.fold(l.name)] }, l));
                } catch (e) {}
            }
        }
    }
    function addToList(name) {
        if (!now.song_id)
            return;
        const hit = playlists.find(l => Fuzzy.fold(l.name) === Fuzzy.fold(name));
        nd(hit ? ["playlist-add", hit.id, now.song_id] : ["playlist-new", now.song_id, name]);
    }
    Item {
        id: cmdline
        property var back: null
        property bool active: false
        property string text: ""
        property int hist: -1
        // Tab freezes the candidates and walks them; typing thaws them.
        property var frozen: null
        property int sel: -1
        readonly property var cands: (frozen || deck.complete(text)).slice(0, 12)
        function walk(d) {
            if (!frozen) {
                frozen = deck.complete(text).slice(0, 12);
                sel = d > 0 ? -1 : 0;
            }
            if (frozen.length === 0)
                return;
            sel = (sel + d + frozen.length) % frozen.length;
            text = frozen[sel].fill;
        }
        function edited(t) {
            frozen = null;
            sel = -1;
            text = t;
        }
        function begin() {
            back = deck.Window.activeFocusItem;
            text = "";
            hist = -1;
            frozen = null;
            sel = -1;
            active = true;
            playlistsProc.running = true;
            picker.loadArtists();
            forceActiveFocus();
        }
        function end() {
            active = false;
            if (back)
                back.forceActiveFocus();
            back = null;
        }
        Keys.onPressed: event => {
            event.accepted = true;
            const k = event.key, ctrl = event.modifiers & Qt.ControlModifier;
            if (k === Qt.Key_Escape || (k === Qt.Key_Backspace && cmdline.text === ""))
                return cmdline.end();
            if (k === Qt.Key_Return || k === Qt.Key_Enter) {
                const line = cmdline.text, chosen = cmdline.frozen && cmdline.sel >= 0 ? cmdline.frozen[cmdline.sel] : null;
                cmdline.end();
                // A library entry chosen in the list plays as is, not searched again.
                if (chosen && chosen.item) {
                    deck.history = deck.history.filter(h => h !== line).concat([line]).slice(-30);
                    return picker.runItem(chosen.item, chosen.how);
                }
                return deck.execute(line);
            }
            if (k === Qt.Key_Tab || (ctrl && k === Qt.Key_N))
                cmdline.walk(1);
            else if (k === Qt.Key_Backtab || (ctrl && k === Qt.Key_P))
                cmdline.walk(-1);
            else if (k === Qt.Key_Up || k === Qt.Key_Down) {
                const h = deck.history;
                if (h.length === 0)
                    return;
                cmdline.hist = k === Qt.Key_Up ? (cmdline.hist < 0 ? h.length - 1 : Math.max(0, cmdline.hist - 1)) : Math.min(h.length - 1, cmdline.hist + 1);
                cmdline.edited(h[cmdline.hist]);
            } else if (k === Qt.Key_Backspace)
                cmdline.edited(ctrl ? cmdline.text.replace(/\S*\s*$/, "") : cmdline.text.slice(0, -1));
            else if (ctrl && k === Qt.Key_U)
                cmdline.edited("");
            else if (!ctrl && event.text.length > 0 && event.text >= " ")
                cmdline.edited((cmdline.text + event.text).slice(0, 120));
        }
    }

    // The picker takes the keyboard; closing it gives it back to the page.
    property string picking: ""
    property var pickBack: null
    function openPicker(source) {
        pickBack = Window.activeFocusItem;
        picking = source;
    }
    function closePicker() {
        picking = "";
        if (pickBack && page !== "")
            pickBack.forceActiveFocus();
        pickBack = null;
    }

    Home {
        id: home
        anchors.fill: parent
        now: deck.now
        accent: deck.accent
        calm: deck.calm
        shown: deck.page === "home"
        onNavigate: page => deck.page = page
        onOpenAlbum: album => deck.openLibrary({ artist: album.artist, artistId: album.artistId, album: album.id, song: "" })
    }
    Library {
        id: library
        anchors.fill: parent
        readOnly: deck.readOnly
        now: deck.now
        accent: deck.accent
        calm: deck.calm
        shown: deck.page === "library"
        onNavigate: page => deck.page = page
        // Going in or up a directory opens another buffer.
        onEntered: from => {
            const e = deck.jumps[deck.jumpAt];
            if (from && e && e.page === "library") {
                const j = deck.jumps.slice();
                j[deck.jumpAt] = { page: "library", target: from, name: deck.libName(from) };
                deck.jumps = j;
            }
            deck.record();
        }
    }
    Visual {
        id: visual
        anchors.fill: parent
        accent: deck.accent
        calm: deck.calm
        shown: deck.page === "visual"
        onNavigate: page => deck.page = page
    }
    MusicMode {
        id: music
        anchors.fill: parent
        now: deck.now
        accent: deck.accent
        veil: deck.veil
        calm: deck.calm
        shown: deck.page === "playing"
        autodj: deck.autodj
        onToggleAutodj: deck.toggleAutodj()
        onNavigate: page => deck.page = page
    }

    // Bufferline: the open buffers, the current one in the accent.
    Row {
        // Bufferline and statusline fade with the pages.
        opacity: deck.page !== "" ? 1 : 0
        visible: opacity > 0
        Behavior on opacity {
            NumberAnimation {
                duration: deck.calm ? 0 : 300
            }
        }
        anchors.right: parent.right
        anchors.rightMargin: 110 * deck.u
        y: 56 * deck.u
        spacing: 18 * deck.u
        Repeater {
            model: deck.buffers
            Row {
                id: buf
                required property var modelData
                required property int index
                readonly property bool current: deck.keyOf(modelData) === deck.currentKey
                spacing: 18 * deck.u
                PlainText {
                    visible: buf.index > 0
                    text: "│"
                    color: deck.dim(0.2)
                    font.family: "IBM Plex Mono"
                    font.pixelSize: 14 * deck.u
                }
                PlainText {
                    width: Math.min(implicitWidth, 260 * deck.u)
                    text: buf.modelData.name || ""
                    color: buf.current ? deck.accent : deck.dim(0.4)
                    font.family: "Hanken Grotesk"
                    font.weight: Font.Bold
                    font.pixelSize: 14 * deck.u
                    font.letterSpacing: 3 * deck.u
                    font.capitalization: Font.AllUppercase
                }
            }
        }
    }

    // The command line's candidates (no which-key: the prefix shows in the statusline, as vim's showcmd).
    Rectangle {
        id: which
        readonly property var entries: cmdline.cands.map((c, i) => ({ key: c.key, desc: c.desc, on: i === cmdline.sel }))
        visible: cmdline.active && entries.length > 0
        x: 110 * deck.u
        width: parent.width - 2 * x
        anchors.bottom: status.top
        anchors.bottomMargin: 10 * deck.u
        height: whichFlow.implicitHeight + 28 * deck.u
        color: Qt.rgba(0x19 / 255, 0x17 / 255, 0x24 / 255, 0.94)
        radius: 6 * deck.u
        Flow {
            id: whichFlow
            x: 18 * deck.u
            y: 14 * deck.u
            width: parent.width - 36 * deck.u
            spacing: 10 * deck.u
            Repeater {
                model: which.entries
                Row {
                    required property var modelData
                    // The command line lists one candidate a line, the chosen one marked.
                    width: cmdline.active ? whichFlow.width : 300 * deck.u
                    spacing: 12 * deck.u
                    PlainText {
                        width: cmdline.active ? Math.min(implicitWidth, 640 * deck.u) : implicitWidth
                        text: (modelData.on ? "▸ " : cmdline.active ? "  " : "") + modelData.key
                        color: modelData.on ? "#" + NixInfo.palette.fg : deck.accent
                        font.family: "IBM Plex Mono"
                        font.weight: Font.Bold
                        font.pixelSize: 15 * deck.u
                    }
                    PlainText {
                        text: modelData.desc
                        color: deck.dim(modelData.on ? 0.95 : 0.6)
                        font.family: "IBM Plex Mono"
                        font.pixelSize: 15 * deck.u
                    }
                }
            }
        }
    }

    // Statusline: mode, where, position, the prefix being typed; on the right what plays.
    property real pos: 0
    Timer {
        running: deck.page !== ""
        interval: 1000
        repeat: true
        triggeredOnStart: true
        onTriggered: {
            const p = deck.player();
            deck.pos = p ? p.position : 0;
        }
    }
    function clock(s) {
        s = Math.max(0, Math.round(s || 0));
        return Math.floor(s / 60) + ":" + String(s % 60).padStart(2, "0");
    }
    Item {
        id: status
        opacity: deck.page !== "" ? 1 : 0
        visible: opacity > 0
        Behavior on opacity {
            NumberAnimation {
                duration: deck.calm ? 0 : 300
            }
        }
        x: 110 * deck.u
        width: parent.width - 2 * x
        height: 30 * deck.u
        anchors.bottom: parent.bottom
        anchors.bottomMargin: 40 * deck.u
        Rectangle {
            id: modePill
            anchors.verticalCenter: parent.verticalCenter
            width: modeText.implicitWidth + 20 * deck.u
            height: parent.height
            radius: 3 * deck.u
            color: deck.accent
            PlainText {
                id: modeText
                anchors.centerIn: parent
                text: cmdline.active ? "COMMAND" : deck.page === "playing" && music.visualFrom >= 0 ? "VISUAL" : "NORMAL"
                color: "#" + NixInfo.palette.bg0
                font.family: "IBM Plex Mono"
                font.weight: Font.Bold
                font.pixelSize: 14 * deck.u
            }
        }
        PlainText {
            anchors.left: modePill.right
            anchors.leftMargin: 18 * deck.u
            anchors.right: playingText.left
            anchors.rightMargin: 24 * deck.u
            anchors.verticalCenter: parent.verticalCenter
            text: {
                if (cmdline.active)
                    return ":" + cmdline.text + "▏";
                if (deck.notice)
                    return deck.notice;
                const where = deck.page === "library" ? (library.path || deck.labels.library) : (deck.labels[deck.page] || "");
                const st = deck.pageItem ? deck.pageItem.status : "";
                return [where, st].filter(x => x).join("   ") + (prefix.pending ? "      " + deck.label(prefix.seq) : "") + (deck.page === "playing" && music.pendingOp ? "      " + music.pendingOp : "");
            }
            color: deck.dim(0.75)
            font.family: "IBM Plex Mono"
            font.pixelSize: 14 * deck.u
        }
        PlainText {
            id: playingText
            anchors.right: parent.right
            anchors.verticalCenter: parent.verticalCenter
            text: {
                const p = deck.player();
                if (!p || !deck.now.track)
                    return "";
                const sign = p.playbackState === MprisPlaybackState.Playing ? "▶" : "⏸";
                const left = Math.max(0, music.queue.length - 1 - Math.max(0, music.queueCurrent));
                return [sign + "  " + deck.now.track, deck.clock(deck.pos) + "/" + deck.clock(p.length),
                        "file " + left, deck.autodj ? "autodj" : ""].filter(x => x).join("   ·   ");
            }
            color: deck.dim(0.6)
            font.family: "IBM Plex Mono"
            font.pixelSize: 14 * deck.u
        }
    }

    Picker {
        id: picker
        anchors.fill: parent
        now: deck.now
        accent: deck.accent
        calm: deck.calm
        source: deck.picking
        buffers: deck.buffers.slice().reverse().map(e => ({ kind: "buffer", id: deck.keyOf(e), name: e.name, artist: e.page === "library" ? "bibliothèque" : "", entry: e, hay: [Fuzzy.fold(e.name)] }))
        keymap: deck.keymap.map(k => ({ kind: "key", id: k.seq, name: deck.label(k.seq) + "    " + k.desc, seq: k.seq, hay: [Fuzzy.fold(k.desc), Fuzzy.fold(deck.label(k.seq))] }))
        onClosed: deck.closePicker()
        onNavigate: page => {
            deck.pickBack = null;
            deck.page = page;
        }
        onOpenTarget: target => {
            deck.pickBack = null;
            deck.openLibrary(target);
        }
        onJump: entry => {
            deck.pickBack = null;
            deck.goTo(entry);
        }
        onRunKey: seq => deck.run(seq)
    }
}
