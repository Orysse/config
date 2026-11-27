import Quickshell
import Quickshell.Io
import Quickshell.Wayland
import QtQuick
import NixInfo

// The player's search (? from any page): type, the whole library answers (artists, albums,
// songs). ↑ ↓ or Ctrl+J/K move, Enter plays, Ctrl+A adds, Tab opens in the library, Escape
// goes back to the page it came from.
PanelWindow {
    id: search
    required property var now
    required property string accent
    property bool calm: false
    property bool shown: false
    property string back: "home"
    signal navigate(string page)
    signal openTarget(var target)

    readonly property color fg: "#" + NixInfo.palette.fg
    readonly property real u: height / 1200
    readonly property real thumbSize: 64 * u
    function dim(a) {
        return Qt.rgba(0xe0 / 255, 0xde / 255, 0xf4 / 255, a);
    }
    function clock(s) {
        s = Math.round(s || 0);
        return Math.floor(s / 60) + ":" + String(s % 60).padStart(2, "0");
    }

    WlrLayershell.layer: WlrLayer.Overlay
    WlrLayershell.namespace: "platine-search"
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
    onShownChanged: if (shown)
        keys.forceActiveFocus()

    property string query: ""
    property var results: []
    property int sel: 0
    readonly property var item: results[sel] ?? null
    onQueryChanged: ask.restart()
    // One request once typing pauses; an answer for an older query is dropped.
    Timer {
        id: ask
        interval: 180
        onTriggered: {
            if (!search.query.trim()) {
                search.results = [];
                return;
            }
            proc.running = false;
            proc.asked = search.query;
            proc.command = [NixInfo.nd, "search", search.query.trim()];
            proc.running = true;
        }
    }
    Process {
        id: proc
        property string asked: ""
        stdout: StdioCollector {
            onStreamFinished: {
                if (proc.asked !== search.query)
                    return;
                // A request cut short by a newer one leaves partial text: keep what is shown.
                try {
                    search.results = JSON.parse(text);
                } catch (e) {
                    return;
                }
                search.sel = 0;
            }
        }
    }
    function nd(args) {
        Quickshell.execDetached([NixInfo.nd].concat(args));
    }
    function play(add) {
        const r = item;
        if (!r)
            return;
        if (r.kind === "artist") {
            open();
            return;
        }
        nd(r.kind === "album" ? ["album", r.id].concat(add ? ["add"] : []) : [add ? "add" : "play", r.id]);
        if (!add)
            navigate("playing");
    }
    function open() {
        const r = item;
        if (r)
            openTarget({ artist: r.kind === "artist" ? r.name : r.artist, artistId: r.artistId, album: r.albumId || "", song: r.kind === "song" ? r.id : "" });
    }

    Item {
        id: page
        anchors.fill: parent
        opacity: search.shown ? 1 : 0
        Behavior on opacity {
            NumberAnimation {
                duration: search.calm ? 0 : 180
            }
        }

        Item {
            id: keys
            Keys.onPressed: event => {
                const k = event.key, ctrl = event.modifiers & Qt.ControlModifier;
                if (k === Qt.Key_Escape)
                    search.navigate(search.back);
                else if (k === Qt.Key_Down || (ctrl && k === Qt.Key_J))
                    search.sel = Math.min(search.results.length - 1, search.sel + 1);
                else if (k === Qt.Key_Up || (ctrl && k === Qt.Key_K))
                    search.sel = Math.max(0, search.sel - 1);
                else if (k === Qt.Key_Return || k === Qt.Key_Enter)
                    search.play(false);
                else if (ctrl && k === Qt.Key_A)
                    search.play(true);
                else if (k === Qt.Key_Tab)
                    search.open();
                else if (k === Qt.Key_Backspace)
                    search.query = ctrl ? "" : search.query.slice(0, -1);
                else if (!ctrl && event.text.length > 0 && event.text >= " ")
                    search.query = (search.query + event.text).slice(0, 100);
                else
                    return;
                event.accepted = true;
            }
        }

        Backdrop {
            anchors.fill: parent
            cover: search.now.cover || ""
            calm: search.calm
            veilAlpha: 0.78
        }

        PlainText {
            x: 110 * search.u
            y: 70 * search.u
            text: "recherche"
            color: search.dim(0.8)
            font.family: "Hanken Grotesk"
            font.weight: Font.Bold
            font.pixelSize: 14 * search.u
            font.letterSpacing: 3 * search.u
            font.capitalization: Font.AllUppercase
        }
        // The query in large type, a block caret after it.
        Row {
            x: 106 * search.u
            y: 104 * search.u
            spacing: 6 * search.u
            PlainText {
                id: typed
                text: search.query
                color: search.fg
                font.family: "Hanken Grotesk"
                font.weight: Font.Black
                font.pixelSize: 64 * search.u
                font.letterSpacing: -1.5 * search.u
            }
            Rectangle {
                anchors.verticalCenter: parent.verticalCenter
                width: 6 * search.u
                height: 56 * search.u
                color: search.accent
            }
        }
        PlainText {
            x: 110 * search.u
            anchors.bottom: parent.bottom
            anchors.bottomMargin: 60 * search.u
            text: "↑ ↓  choisir  ·  entrée  jouer  ·  ctrl a  ajouter  ·  tab  bibliothèque  ·  échap  retour"
            color: search.dim(0.35)
            font.family: "IBM Plex Mono"
            font.pixelSize: 15 * search.u
        }

        ListView {
            id: list
            x: 110 * search.u
            y: 220 * search.u
            width: Math.min(parent.width - 2 * x, 1100 * search.u)
            height: parent.height - y - 130 * search.u
            clip: true
            interactive: false
            model: search.results
            currentIndex: search.sel
            highlightRangeMode: ListView.ApplyRange
            preferredHighlightBegin: height * 0.2
            preferredHighlightEnd: height * 0.8
            highlightMoveDuration: search.calm ? 0 : 160
            highlight: Item {}
            delegate: Item {
                id: row
                required property var modelData
                required property int index
                readonly property bool isSel: index === search.sel
                width: list.width
                height: search.thumbSize + 18 * search.u
                // The chosen one: a piece of fil at its left.
                Rectangle {
                    visible: row.isSel
                    x: 0
                    anchors.verticalCenter: parent.verticalCenter
                    width: 4 * search.u
                    height: search.thumbSize * 0.6
                    color: search.accent
                }
                PlainText {
                    x: 18 * search.u
                    width: 80 * search.u
                    anchors.verticalCenter: parent.verticalCenter
                    text: ({ artist: "artiste", album: "album", song: "titre" })[row.modelData.kind]
                    color: search.dim(0.35)
                    font.family: "Hanken Grotesk"
                    font.weight: Font.Bold
                    font.pixelSize: 11 * search.u
                    font.letterSpacing: 2 * search.u
                    font.capitalization: Font.AllUppercase
                }
                Sleeve {
                    id: art
                    x: 110 * search.u
                    anchors.verticalCenter: parent.verticalCenter
                    width: search.thumbSize
                    height: search.thumbSize
                    visible: row.modelData.kind !== "artist"
                    name: row.modelData.album || row.modelData.name
                    source: row.modelData.albumId && search.ready[row.modelData.albumId] ? "file://" + NixInfo.runtime + "/thumbs/" + row.modelData.albumId + ".img" : ""
                    opacity: row.isSel ? 1 : 0.7
                    Component.onCompleted: search.want(row.modelData.albumId)
                }
                Column {
                    x: art.x + search.thumbSize + 24 * search.u
                    width: parent.width - x
                    anchors.verticalCenter: parent.verticalCenter
                    PlainText {
                        width: parent.width
                        text: row.modelData.name
                        elide: Text.ElideRight
                        color: row.isSel ? search.fg : search.dim(0.65)
                        font.family: "Hanken Grotesk"
                        font.weight: Font.Bold
                        font.pixelSize: 24 * search.u
                    }
                    PlainText {
                        width: parent.width
                        visible: text !== ""
                        text: {
                            const r = row.modelData;
                            if (r.kind === "album")
                                return [r.artist, r.year || ""].filter(x => x).join("  ·  ");
                            if (r.kind === "song")
                                return [r.artist, r.album, search.clock(r.duration)].filter(x => x).join("  ·  ");
                            return "";
                        }
                        elide: Text.ElideRight
                        color: search.dim(row.isSel ? 0.6 : 0.35)
                        font.family: "IBM Plex Serif"
                        font.italic: true
                        font.pixelSize: 16 * search.u
                    }
                }
                MouseArea {
                    anchors.fill: parent
                    onClicked: search.sel = row.index
                    onDoubleClicked: search.play(false)
                }
            }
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
        onTriggered: if (search.wanted.length > 0 && !thumbs.running) {
            thumbs.command = [NixInfo.nd, "thumbs"].concat(search.wanted.slice(0, 60));
            search.wanted = search.wanted.slice(60);
            thumbs.running = true;
        }
    }
    Process {
        id: thumbs
        stdout: SplitParser {
            onRead: id => {
                const r = Object.assign({}, search.ready);
                r[id] = true;
                search.ready = r;
            }
        }
        onExited: fetch.restart()
    }
}
