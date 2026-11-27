import Quickshell
import Quickshell.Io
import Quickshell.Wayland
import QtQuick
import NixInfo

// The player's home (Super+M): rows of albums by their sleeves. Recently played, recently added,
// most played, at random, starred. j/k rows, h/l along a row, Enter play, a add to the queue,
// o open in the library; Tab / 1 2 3 the other pages, Escape close.
PanelWindow {
    id: home
    required property var now
    required property string accent
    property bool calm: false
    property bool shown: false
    signal navigate(string page)
    signal openAlbum(var album)

    readonly property color fg: "#" + NixInfo.palette.fg
    readonly property real u: height / 1200
    readonly property real tile: 190 * u
    function dim(a) {
        return Qt.rgba(0xe0 / 255, 0xde / 255, 0xf4 / 255, a);
    }

    WlrLayershell.layer: WlrLayer.Overlay
    WlrLayershell.namespace: "platine-home"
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
    onShownChanged: if (shown) {
        keys.forceActiveFocus();
        refresh();
    }

    // ---------- rows ----------
    readonly property var kinds: [["recent", "écoutés récemment"], ["newest", "ajoutés récemment"], ["frequent", "les plus écoutés"], ["random", "au hasard"], ["starred", "favoris"], ["playlists", "playlists"]]
    property var rows: [[], [], [], [], [], []]
    property int row: 0
    property var col: [0, 0, 0, 0, 0, 0]
    function setRow(k, list) {
        const r = rows.slice();
        r[k] = list;
        rows = r;
    }
    function refresh() {
        for (let k = 0; k < kinds.length; k++)
            loaders.itemAt(k).reload();
    }
    Repeater {
        id: loaders
        model: home.kinds.length
        Item {
            required property int index
            function reload() {
                proc.running = false;
                proc.running = true;
            }
            Process {
                id: proc
                command: home.kinds[index][0] === "playlists" ? [NixInfo.nd, "playlists"] : [NixInfo.nd, "albums", home.kinds[index][0]]
                stdout: StdioCollector {
                    onStreamFinished: {
                        try {
                            home.setRow(index, JSON.parse(text));
                        } catch (e) {
                            home.setRow(index, []);
                        }
                    }
                }
            }
        }
    }
    readonly property var album: (rows[row] || [])[col[row]] ?? null
    // Playlists play through their own command; the other rows are albums.
    readonly property string verb: kinds[row][0] === "playlists" ? "playlist" : "album"
    function setCol(i) {
        const c = col.slice();
        c[row] = Math.max(0, Math.min((rows[row] || []).length - 1, i));
        col = c;
    }
    function nd(args) {
        Quickshell.execDetached([NixInfo.nd].concat(args));
    }

    Item {
        id: page
        anchors.fill: parent
        opacity: home.shown ? 1 : 0
        Behavior on opacity {
            NumberAnimation {
                duration: home.calm ? 0 : 180
            }
        }

        Item {
            id: keys
            Keys.onPressed: event => {
                const k = event.key, shift = event.modifiers & Qt.ShiftModifier;
                if (k === Qt.Key_Escape)
                    home.navigate("");
                else if (k === Qt.Key_Question)
                    home.navigate("search");
                else if (k === Qt.Key_Tab)
                    home.navigate("library");
                else if (k === Qt.Key_Backtab)
                    home.navigate("playing");
                else if (k === Qt.Key_2)
                    home.navigate("library");
                else if (k === Qt.Key_3)
                    home.navigate("playing");
                else if (k === Qt.Key_J || k === Qt.Key_Down)
                    home.row = Math.min(home.kinds.length - 1, home.row + 1);
                else if (k === Qt.Key_K || k === Qt.Key_Up)
                    home.row = Math.max(0, home.row - 1);
                else if (k === Qt.Key_L || k === Qt.Key_Right)
                    home.setCol(home.col[home.row] + 1);
                else if (k === Qt.Key_H || k === Qt.Key_Left)
                    home.setCol(home.col[home.row] - 1);
                else if (k === Qt.Key_G)
                    home.setCol(shift ? 999 : 0);
                else if ((k === Qt.Key_Return || k === Qt.Key_Enter) && home.album) {
                    // Play it and show it: staying on the home gave no sign anything happened.
                    home.nd([home.verb, home.album.id]);
                    home.navigate("playing");
                }
                else if (k === Qt.Key_A && home.album)
                    home.nd([home.verb, home.album.id, "add"]);
                else if (k === Qt.Key_O && home.album && home.verb === "album")
                    home.openAlbum(home.album);
                else if (k === Qt.Key_R)
                    home.refresh();
                else
                    return;
                event.accepted = true;
            }
        }

        Backdrop {
            anchors.fill: parent
            cover: home.now.cover || ""
            calm: home.calm
            veilAlpha: 0.7
        }

        PlayerNav {
            anchors.right: parent.right
            anchors.rightMargin: 110 * home.u
            y: 56 * home.u
            u: home.u
            current: "home"
        }
        PlainText {
            x: 110 * home.u
            anchors.bottom: parent.bottom
            anchors.bottomMargin: 60 * home.u
            text: "j k  rangée  ·  h l  album  ·  entrée  jouer  ·  a  ajouter  ·  o  ouvrir  ·  r  rafraîchir  ·  ?  chercher  ·  tab  pages  ·  échap"
            color: home.dim(0.35)
            font.family: "IBM Plex Mono"
            font.pixelSize: 15 * home.u
        }

        // The rows, the current one kept in view.
        ListView {
            id: rowsView
            x: 110 * home.u
            y: 120 * home.u
            width: parent.width - x
            height: parent.height - y - 130 * home.u
            clip: true
            interactive: false
            model: home.kinds.length
            currentIndex: home.row
            highlightRangeMode: ListView.ApplyRange
            preferredHighlightBegin: 0
            preferredHighlightEnd: height * 0.6
            highlightMoveDuration: home.calm ? 0 : 220
            highlight: Item {}
            delegate: Item {
                id: shelf
                required property int index
                readonly property bool current: index === home.row
                width: rowsView.width
                height: home.tile + 120 * home.u
                PlainText {
                    text: home.kinds[shelf.index][1]
                    color: shelf.current ? home.dim(0.8) : home.dim(0.4)
                    font.family: "Hanken Grotesk"
                    font.weight: Font.Bold
                    font.pixelSize: 14 * home.u
                    font.letterSpacing: 3 * home.u
                    font.capitalization: Font.AllUppercase
                }
                ListView {
                    id: tiles
                    y: 34 * home.u
                    width: parent.width
                    height: home.tile + 80 * home.u
                    orientation: ListView.Horizontal
                    spacing: 26 * home.u
                    interactive: false
                    clip: true
                    model: home.rows[shelf.index]
                    currentIndex: home.col[shelf.index]
                    highlightRangeMode: ListView.ApplyRange
                    preferredHighlightBegin: 0
                    preferredHighlightEnd: width - 220 * home.u - home.tile
                    highlightMoveDuration: home.calm ? 0 : 200
                    highlight: Item {}
                    delegate: Item {
                        id: tileItem
                        required property var modelData
                        required property int index
                        readonly property bool sel: shelf.current && index === home.col[shelf.index]
                        width: home.tile
                        height: tiles.height
                        Sleeve {
                            id: art
                            width: home.tile
                            height: home.tile
                            name: tileItem.modelData.name
                            source: home.ready[tileItem.modelData.id] ? "file://" + NixInfo.runtime + "/thumbs/" + tileItem.modelData.id + ".img" : ""
                            opacity: tileItem.sel || !shelf.current ? 1 : 0.6
                            Component.onCompleted: home.want(tileItem.modelData.id)
                        }
                        // The chosen one: a piece of fil under its sleeve.
                        Rectangle {
                            visible: tileItem.sel
                            y: home.tile + 8 * home.u
                            width: 40 * home.u
                            height: 4 * home.u
                            color: home.accent
                        }
                        Column {
                            y: home.tile + 20 * home.u
                            width: home.tile
                            PlainText {
                                width: parent.width
                                text: tileItem.modelData.name
                                elide: Text.ElideRight
                                color: tileItem.sel ? home.fg : home.dim(0.6)
                                font.family: "Hanken Grotesk"
                                font.weight: Font.Bold
                                font.pixelSize: 18 * home.u
                            }
                            PlainText {
                                width: parent.width
                                text: tileItem.modelData.artist
                                elide: Text.ElideRight
                                color: home.dim(tileItem.sel ? 0.6 : 0.35)
                                font.family: "IBM Plex Serif"
                                font.italic: true
                                font.pixelSize: 14 * home.u
                            }
                        }
                        MouseArea {
                            anchors.fill: parent
                            onClicked: {
                                home.row = shelf.index;
                                home.setCol(tileItem.index);
                            }
                            onDoubleClicked: home.nd([home.kinds[shelf.index][0] === "playlists" ? "playlist" : "album", tileItem.modelData.id])
                        }
                    }
                }
            }
        }
    }

    // Thumbnails, from the same cache as the library (platine-nd thumbs prints each one ready).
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
        onTriggered: if (home.wanted.length > 0 && !thumbs.running) {
            thumbs.command = [NixInfo.nd, "thumbs"].concat(home.wanted.slice(0, 60));
            home.wanted = home.wanted.slice(60);
            thumbs.running = true;
        }
    }
    Process {
        id: thumbs
        stdout: SplitParser {
            onRead: id => {
                const r = Object.assign({}, home.ready);
                r[id] = true;
                home.ready = r;
            }
        }
        onExited: fetch.restart()
    }
}
