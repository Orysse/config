import Quickshell
import Quickshell.Io
import Quickshell.Wayland
import Quickshell.Services.Mpris
import QtQuick
import QtQuick.Effects
import NixInfo
import "Player.js" as Player
import "Curves.js" as Curves

// Music mode (Super+P): the playing album as a reader. Cover and liner notes on the left,
// synced lyrics on the right (from Navidrome, written by the follower to lyrics.json), both
// stereo channels at the bottom, which are also the seek bar. While open it takes the keyboard:
// Space, arrows (10 s), N/P, Escape. Clicking a lyric line or the channels seeks there.
PanelWindow {
    id: mode
    required property var now
    required property string accent
    property string veil: "#" + NixInfo.palette.bg0
    property bool calm: false
    property bool shown: false
    property bool autodj: false
    signal navigate(string page)
    signal toggleAutodj

    readonly property color fg: "#" + NixInfo.palette.fg
    readonly property color dim: Qt.rgba(0xe0 / 255, 0xde / 255, 0xf4 / 255, 0.6)
    readonly property string sans: "Hanken Grotesk"
    readonly property string mono: "IBM Plex Mono"
    // The human voice: what is said or sung, beside the grotesque that structures.
    readonly property string serif: "IBM Plex Serif"
    readonly property real u: height / 1200
    readonly property int nBars: 96

    WlrLayershell.layer: WlrLayer.Overlay
    WlrLayershell.namespace: "platine-music"
    WlrLayershell.keyboardFocus: shown ? WlrKeyboardFocus.Exclusive : WlrKeyboardFocus.None
    exclusionMode: ExclusionMode.Ignore
    anchors {
        top: true
        bottom: true
        left: true
        right: true
    }
    color: "transparent"
    visible: shown || page.opacity > 0 || pull > 0

    // Opening, three gestures in a row: the house lights go down (the page fades in, out of
    // focus), the sleeve is pulled from the crate on the left, and the text comes into focus.
    readonly property real sleeveX: 110 * u
    readonly property real sleeveY: 110 * u
    readonly property real sleeveW: 640 * u
    property real pull: shown ? 1 : 0
    Behavior on pull {
        id: pullB
        SequentialAnimation {
            PauseAnimation { duration: mode.calm || !(pullB.targetValue > 0.5) ? 0 : 120 }
            NumberAnimation {
                duration: mode.calm ? 0 : ((pullB.targetValue > 0.5) ? Curves.sheetMs : Curves.leaveMs)
                easing.type: Easing.Bezier
                easing.bezierCurve: Curves.springCurve
            }
        }
    }
    property real blurIn: shown ? 0 : 1
    Behavior on blurIn {
        id: blurB
        SequentialAnimation {
            PauseAnimation { duration: mode.calm || !(blurB.targetValue < 0.5) ? 0 : 200 }
            NumberAnimation {
                duration: mode.calm ? 0 : 380
                easing.type: Easing.Bezier
                easing.bezierCurve: Curves.springCurve
            }
        }
    }
    onShownChanged: if (shown) keys.forceActiveFocus()


    readonly property var player: Player.pick(Mpris.players.values)
    readonly property bool playing: player !== null && player.playbackState === MprisPlaybackState.Playing
    readonly property real length: player ? player.length : 0
    readonly property real position: player ? player.position : 0
    readonly property real progress: length > 0 ? Math.min(1, position / length) : 0
    function clock(s) {
        s = Math.max(0, Math.floor(s));
        return Math.floor(s / 60) + ":" + String(s % 60).padStart(2, "0");
    }
    function seek(seconds) {
        if (player && player.canSeek)
            player.position = Math.max(0, Math.min(length, seconds));
    }
    // MPRIS position is not pushed: poll it often enough for the lyrics to follow.
    Timer {
        running: mode.visible && mode.player !== null
        interval: 200
        repeat: true
        onTriggered: mode.player.positionChanged()
    }

    // Lyrics and file details, written by the follower for the current track.
    // The queue, from platine-nd's mirror (no URLs): Q switches the right column between the
    // lyrics and the queue. In the queue: j/k choose, Enter plays, x removes, J/K move, g/G ends.
    property bool showQueue: false
    property var queue: []
    property int queueSel: 0
    readonly property int queueCurrent: queue.findIndex(e => e.id === now.song_id)
    onShowQueueChanged: if (showQueue) queueSel = Math.max(0, queueCurrent)
    FileView {
        path: NixInfo.runtime + "/queue.json"
        watchChanges: true
        onFileChanged: reload()
        onLoaded: {
            try {
                mode.queue = JSON.parse(text());
            } catch (e) {
                mode.queue = [];
            }
        }
        onLoadFailed: mode.queue = []
    }
    function nd(args) {
        Quickshell.execDetached([NixInfo.nd].concat(args));
    }
    function queueKey(event) {
        const n = queue.length, i = queueSel, shift = event.modifiers & Qt.ShiftModifier;
        if (n === 0)
            return false;
        if (event.key === Qt.Key_J && shift) {
            if (i < n - 1) {
                nd(["move", String(i), "d"]);
                queueSel = i + 1;
            }
        } else if (event.key === Qt.Key_K && shift) {
            if (i > 0) {
                nd(["move", String(i), "u"]);
                queueSel = i - 1;
            }
        } else if (event.key === Qt.Key_J || event.key === Qt.Key_Down)
            queueSel = Math.min(n - 1, i + 1);
        else if (event.key === Qt.Key_K || event.key === Qt.Key_Up)
            queueSel = Math.max(0, i - 1);
        else if (event.key === Qt.Key_G)
            queueSel = shift ? n - 1 : 0;
        else if (event.key === Qt.Key_Return || event.key === Qt.Key_Enter)
            nd(["jump", String(i)]);
        else if (event.key === Qt.Key_X || event.key === Qt.Key_Delete) {
            nd(["remove", String(i)]);
            queueSel = Math.max(0, Math.min(i, n - 2));
        } else
            return false;
        return true;
    }

    // + : add the playing song to a playlist, or to a new one named on the spot. The right
    // column lists them; j/k choose, Enter adds, Escape leaves. On "nouvelle playlist", typing
    // names it and Enter creates it with the song.
    property bool showLists: false
    property var lists: []
    property int listSel: 0
    property string newName: ""
    readonly property var listRows: [{ id: "", name: newName ? newName : "nouvelle playlist…", artist: newName ? "entrée  créer" : "tapez un nom" }].concat(lists)
    function openLists() {
        newName = "";
        listSel = 0;
        showQueue = false;
        showLists = true;
        listsProc.running = true;
    }
    Process {
        id: listsProc
        command: [NixInfo.nd, "playlists"]
        stdout: StdioCollector {
            onStreamFinished: {
                try {
                    mode.lists = JSON.parse(text);
                } catch (e) {
                    mode.lists = [];
                }
            }
        }
    }
    function listsKey(event) {
        const k = event.key, n = listRows.length, ctrl = event.modifiers & Qt.ControlModifier;
        if (k === Qt.Key_Escape)
            showLists = false;
        else if (k === Qt.Key_Down || (k === Qt.Key_J && (listSel > 0 || ctrl)))
            listSel = Math.min(n - 1, listSel + 1);
        else if (k === Qt.Key_Up || (k === Qt.Key_K && (listSel > 0 || ctrl)))
            listSel = Math.max(0, listSel - 1);
        else if (k === Qt.Key_Return || k === Qt.Key_Enter) {
            if (listSel === 0 && !newName.trim())
                return true;
            nd(listSel === 0 ? ["playlist-new", now.song_id, newName.trim()] : ["playlist-add", listRows[listSel].id, now.song_id]);
            showLists = false;
        } else if (listSel === 0 && k === Qt.Key_Backspace)
            newName = newName.slice(0, -1);
        else if (listSel === 0 && !ctrl && event.text.length > 0 && event.text >= " ")
            newName = (newName + event.text).slice(0, 80);
        else
            return false;
        return true;
    }

    property var details: ({})
    // Favourite: now.json says it when the track starts; s flips it here at once (the follower
    // only rereads the song on the next track).
    property var stars: ({})
    readonly property bool starred: now.song_id in stars ? stars[now.song_id] : !!now.starred
    function toggleStar() {
        const id = now.song_id, on = !starred, s = Object.assign({}, stars);
        s[id] = on;
        stars = s;
        Quickshell.execDetached([NixInfo.nd, on ? "star" : "unstar", id]);
    }
    FileView {
        path: NixInfo.runtime + "/lyrics.json"
        watchChanges: true
        onFileChanged: reload()
        onLoaded: {
            try {
                mode.details = JSON.parse(text());
            } catch (e) {
                mode.details = {};
            }
        }
        onLoadFailed: mode.details = {}
    }
    readonly property var lines: details.lines || []
    readonly property bool synced: !!details.synced && lines.length > 0
    readonly property int current: {
        if (!synced)
            return -1;
        let i = -1;
        for (let k = 0; k < lines.length; k++) {
            if (lines[k].t <= position + 0.15)
                i = k;
            else
                break;
        }
        return i;
    }

    // Both channels from cava: the left half is the left channel high to low, the right half
    // the right channel low to high. Shown low to high, left above the line, right below.
    property var left: []
    property var right: []
    Process {
        running: mode.visible && mode.playing && !mode.calm
        command: [NixInfo.cava, "-p", NixInfo.cavaStereoConf]
        stdout: SplitParser {
            onRead: data => {
                const v = data.split(";").slice(0, 2 * mode.nBars).map(Number);
                mode.left = v.slice(0, mode.nBars).reverse();
                mode.right = v.slice(mode.nBars, 2 * mode.nBars);
            }
        }
        onRunningChanged: if (!running) {
            mode.left = [];
            mode.right = [];
        }
    }

    Item {
        id: page
        anchors.fill: parent
        opacity: mode.shown ? 1 : 0
        Behavior on opacity {
        id: opacityB
            NumberAnimation {
                duration: mode.calm ? 0 : ((opacityB.targetValue > 0.5) ? 300 : Curves.leaveMs)
                // Opening: the house lights going down (InQuad); closing: the shared leave curve.
                easing.type: (opacityB.targetValue > 0.5) ? Easing.InQuad : Easing.Bezier
                easing.bezierCurve: Curves.springCurve
            }
        }
        // Out of focus while the lights go down, then sharp (the sleeve is drawn above, sharp).
        layer.enabled: mode.blurIn > 0
        layer.effect: MultiEffect {
            blurEnabled: true
            blurMax: 48
            blur: mode.blurIn
        }

        Item {
            id: keys
            focus: true
            Keys.onPressed: event => {
                const p = mode.player;
                if (mode.showLists && mode.listsKey(event)) {}
                else if (event.key === Qt.Key_Escape)
                    mode.navigate("");
                else if (event.key === Qt.Key_Question)
                    mode.navigate("search");
                else if (event.key === Qt.Key_Tab || event.key === Qt.Key_1)
                    mode.navigate("home");
                else if (event.key === Qt.Key_Backtab || event.key === Qt.Key_2)
                    mode.navigate("library");
                else if (!p)
                    return;
                else if (event.key === Qt.Key_Q) {
                    mode.showLists = false;
                    mode.showQueue = !mode.showQueue;
                }
                else if (event.key === Qt.Key_Plus && mode.now.song_id)
                    mode.openLists();
                else if (event.key === Qt.Key_D)
                    mode.toggleAutodj();
                else if (event.key === Qt.Key_S && mode.now.song_id)
                    mode.toggleStar();
                else if (mode.showQueue && mode.queueKey(event)) {}
                else if (event.key === Qt.Key_Space && p.canTogglePlaying)
                    p.togglePlaying();
                else if (event.key === Qt.Key_Left)
                    mode.seek(mode.position - 10);
                else if (event.key === Qt.Key_Right)
                    mode.seek(mode.position + 10);
                else if (event.key === Qt.Key_P && p.canGoPrevious)
                    p.previous();
                else if (event.key === Qt.Key_N && p.canGoNext)
                    p.next();
                else
                    return;
                event.accepted = true;
            }
        }

        // Background: the cover blurred, the album-hue veil, grain.
        Backdrop {
            anchors.fill: parent
            cover: mode.now.cover || ""
            calm: mode.calm
            veil: mode.veil
            saturation: 0.4
            brightness: -0.3
        }

        // Left: cover and liner notes.
        PlainText {
            x: mode.sleeveX + 4 * mode.u
            y: mode.sleeveY + mode.sleeveW + 50 * mode.u
            width: mode.sleeveW
            text: [mode.now.artist, mode.now.album, mode.now.year].filter(x => x).join("  ·  ")
            elide: Text.ElideRight
            color: mode.dim
            font.family: mode.serif
            font.italic: true
            font.pixelSize: 24 * mode.u
        }
        PlainText {
            id: title
            x: mode.sleeveX
            y: mode.sleeveY + mode.sleeveW + 84 * mode.u
            width: mode.sleeveW + 60 * mode.u
            text: mode.now.track || "à l'arrêt"
            elide: Text.ElideRight
            fontSizeMode: Text.HorizontalFit
            minimumPixelSize: 36 * mode.u
            color: mode.fg
            font.family: mode.sans
            font.weight: Font.Black
            font.pixelSize: 76 * mode.u
            font.letterSpacing: -2 * mode.u
        }
        PlainText {
            x: mode.sleeveX + 4 * mode.u
            y: title.y + title.height + 14 * mode.u
            text: {
                const d = mode.details, parts = [];
                if (d.track_no)
                    parts.push("piste " + d.track_no);
                if (d.suffix)
                    parts.push(d.suffix.toUpperCase() + (d.rate ? " " + String(d.rate / 1000).replace(".", ",") + " kHz" : "") + (d.bits ? " · " + d.bits + " bits" : ""));
                return parts.join("  ·  ");
            }
            color: mode.dim
            font.family: mode.mono
            font.pixelSize: 18 * mode.u
            PlainText {
                x: parent.width + (parent.text ? 24 : 0) * mode.u
                visible: mode.starred
                text: "favori"
                color: mode.accent
                font.family: mode.sans
                font.weight: Font.Bold
                font.pixelSize: 14 * mode.u
                font.letterSpacing: 3 * mode.u
                font.capitalization: Font.AllUppercase
                anchors.baseline: parent.baseline
            }
        }

        // Right: lyrics, the current line lit and kept a third of the way down.
        PlainText {
            x: 900 * mode.u
            y: 110 * mode.u
            text: mode.showLists ? "playlists  ·  j k  entrée  ajouter  ·  échap" : (mode.showQueue ? "file  ·  j k  entrée  x  J K" : "paroles  ·  q  la file") + "  ·  +  playlist  ·  s  favori  ·  d  autodj " + (mode.autodj ? "oui" : "non")
            color: mode.dim
            font.family: mode.sans
            font.weight: Font.Bold
            font.pixelSize: 16 * mode.u
            font.letterSpacing: 3.5 * mode.u
            font.capitalization: Font.AllUppercase
        }
        PlainText {
            x: 900 * mode.u
            y: 160 * mode.u
            visible: mode.lines.length === 0 && !mode.showQueue && !mode.showLists
            text: "pas de paroles pour ce morceau"
            color: Qt.rgba(0xe0 / 255, 0xde / 255, 0xf4 / 255, 0.35)
            font.family: mode.sans
            font.weight: Font.Bold
            font.pixelSize: 40 * mode.u
        }
        ListView {
            id: lyrics
            visible: !mode.showQueue && !mode.showLists
            x: 900 * mode.u
            y: 160 * mode.u
            width: parent.width - x - 110 * mode.u
            height: 640 * mode.u
            clip: true
            interactive: !mode.synced
            model: mode.lines
            spacing: 10 * mode.u
            currentIndex: mode.current
            highlightRangeMode: mode.synced ? ListView.ApplyRange : ListView.NoHighlightRange
            preferredHighlightBegin: height / 3
            preferredHighlightEnd: height / 3 + 60 * mode.u
            highlightMoveDuration: mode.calm ? 0 : 400
            // ApplyRange only scrolls to keep a highlight in range: an empty one, then.
            highlight: Item {}
            delegate: PlainText {
                id: line
                required property var modelData
                required property int index
                width: lyrics.width
                text: modelData.text
                wrapMode: Text.Wrap
                color: !mode.synced || index === mode.current ? mode.fg : index < mode.current ? Qt.rgba(0xe0 / 255, 0xde / 255, 0xf4 / 255, 0.45) : Qt.rgba(0xe0 / 255, 0xde / 255, 0xf4 / 255, 0.28)
                font.family: mode.serif
                font.italic: true
                font.weight: Font.Medium
                font.pixelSize: 40 * mode.u
                Behavior on color {
                    ColorAnimation {
                        duration: mode.calm ? 0 : 250
                    }
                }
                MouseArea {
                    anchors.fill: parent
                    enabled: mode.synced
                    cursorShape: enabled ? Qt.PointingHandCursor : Qt.ArrowCursor
                    onClicked: mode.seek(line.modelData.t)
                }
            }
        }

        // The playlists (+), in the queue's style; the first row is a new one, named as typed.
        ListView {
            id: listsView
            visible: mode.showLists
            x: 900 * mode.u
            y: 160 * mode.u
            width: parent.width - x - 110 * mode.u
            height: 640 * mode.u
            clip: true
            interactive: false
            model: mode.listRows
            currentIndex: mode.listSel
            highlightRangeMode: ListView.ApplyRange
            preferredHighlightBegin: height / 3
            preferredHighlightEnd: height / 3 + 60 * mode.u
            highlightMoveDuration: mode.calm ? 0 : 300
            highlight: Item {}
            delegate: Item {
                id: plRow
                required property var modelData
                required property int index
                readonly property bool sel: index === mode.listSel
                width: listsView.width
                height: 64 * mode.u
                Rectangle {
                    visible: plRow.sel
                    anchors.verticalCenter: parent.verticalCenter
                    width: 18 * mode.u
                    height: 4 * mode.u
                    color: mode.accent
                }
                Column {
                    x: 34 * mode.u
                    anchors.verticalCenter: parent.verticalCenter
                    width: parent.width - x
                    PlainText {
                        width: parent.width
                        text: plRow.modelData.name
                        elide: Text.ElideRight
                        color: plRow.sel ? mode.fg : Qt.rgba(0xe0 / 255, 0xde / 255, 0xf4 / 255, 0.55)
                        font.family: mode.sans
                        font.weight: Font.Bold
                        font.italic: plRow.index === 0 && !mode.newName
                        font.pixelSize: 30 * mode.u
                    }
                    PlainText {
                        width: parent.width
                        text: plRow.modelData.artist
                        elide: Text.ElideRight
                        color: Qt.rgba(0xe0 / 255, 0xde / 255, 0xf4 / 255, plRow.sel ? 0.6 : 0.35)
                        font.family: mode.serif
                        font.italic: true
                        font.pixelSize: 18 * mode.u
                    }
                }
            }
        }

        ListView {
            id: queueView
            visible: mode.showQueue && !mode.showLists
            x: 900 * mode.u
            y: 160 * mode.u
            width: parent.width - x - 110 * mode.u
            height: 640 * mode.u
            clip: true
            model: mode.queue
            currentIndex: mode.queueSel
            highlightRangeMode: ListView.ApplyRange
            preferredHighlightBegin: height / 3
            preferredHighlightEnd: height / 3 + 60 * mode.u
            highlightMoveDuration: mode.calm ? 0 : 300
            highlight: Item {}
            delegate: Item {
                id: entry
                required property var modelData
                required property int index
                readonly property bool sel: index === mode.queueSel
                readonly property bool playing: index === mode.queueCurrent
                width: queueView.width
                height: 64 * mode.u
                // The playing one carries a piece of fil; the chosen one is in full white.
                Rectangle {
                    visible: entry.playing
                    x: 0
                    anchors.verticalCenter: parent.verticalCenter
                    width: 18 * mode.u
                    height: 4 * mode.u
                    color: mode.accent
                }
                Column {
                    x: 34 * mode.u
                    anchors.verticalCenter: parent.verticalCenter
                    width: parent.width - x
                    PlainText {
                        width: parent.width
                        text: entry.modelData.title
                        elide: Text.ElideRight
                        color: entry.sel ? mode.fg : entry.index < mode.queueCurrent ? Qt.rgba(0xe0 / 255, 0xde / 255, 0xf4 / 255, 0.3) : Qt.rgba(0xe0 / 255, 0xde / 255, 0xf4 / 255, 0.55)
                        font.family: mode.sans
                        font.weight: Font.Bold
                        font.pixelSize: 30 * mode.u
                    }
                    PlainText {
                        width: parent.width
                        text: [entry.modelData.artist, mode.clock(entry.modelData.duration)].filter(x => x).join("  ·  ")
                        elide: Text.ElideRight
                        color: Qt.rgba(0xe0 / 255, 0xde / 255, 0xf4 / 255, entry.sel ? 0.6 : 0.35)
                        font.family: mode.serif
                        font.italic: true
                        font.pixelSize: 18 * mode.u
                    }
                }
                MouseArea {
                    anchors.fill: parent
                    onClicked: mode.queueSel = entry.index
                    onDoubleClicked: mode.nd(["jump", String(entry.index)])
                }
            }
        }

        PlayerNav {
            anchors.right: parent.right
            anchors.rightMargin: 110 * mode.u
            y: 56 * mode.u
            u: mode.u
            current: "playing"
        }
        // Bottom: both channels, the played part in the accent; click to seek.
        PlainText {
            anchors.right: parent.right
            anchors.rightMargin: 110 * mode.u
            y: 880 * mode.u
            visible: mode.length > 0
            text: mode.clock(mode.position) + " / " + mode.clock(mode.length)
            color: mode.dim
            font.family: mode.mono
            font.pixelSize: 18 * mode.u
        }
        Item {
            id: channels
            x: 110 * mode.u
            y: 940 * mode.u
            width: parent.width - 220 * mode.u
            height: 220 * mode.u
            readonly property real bw: width / mode.nBars
            Repeater {
                model: mode.nBars
                Item {
                    required property int index
                    readonly property color tone: index < Math.floor(mode.nBars * mode.progress) ? mode.accent : Qt.rgba(0xe0 / 255, 0xde / 255, 0xf4 / 255, 0.28)
                    x: index * channels.bw
                    width: channels.bw - 4 * mode.u
                    height: channels.height
                    Rectangle {
                        anchors.bottom: parent.verticalCenter
                        anchors.bottomMargin: 4 * mode.u
                        width: parent.width
                        radius: 2
                        color: parent.tone
                        height: (4 + (mode.left.length ? mode.left[parent.index] : 6)) * mode.u
                        Behavior on height {
                            NumberAnimation {
                                duration: 70
                            }
                        }
                    }
                    Rectangle {
                        anchors.top: parent.verticalCenter
                        anchors.topMargin: 4 * mode.u
                        width: parent.width
                        radius: 2
                        color: parent.tone
                        height: (4 + (mode.right.length ? mode.right[parent.index] : 6)) * mode.u
                        Behavior on height {
                            NumberAnimation {
                                duration: 70
                            }
                        }
                    }
                }
            }
            MouseArea {
                anchors.fill: parent
                enabled: mode.length > 0
                cursorShape: Qt.PointingHandCursor
                onClicked: mouse => mode.seek(mouse.x / width * mode.length)
            }
        }
    }

    // The sleeve, above the page (sharp while the page comes into focus): pulled in from the left
    // edge like a record taken out of the crate.
    Item {
        id: crate
        readonly property real away: (1 - mode.pull) * (mode.sleeveX + mode.sleeveW + 60 * mode.u)
        visible: mode.pull > 0
        x: mode.sleeveX - away
        y: mode.sleeveY
        width: mode.sleeveW
        height: mode.sleeveW
        Sleeve {
            anchors.fill: parent
            source: mode.now.cover ? "file://" + mode.now.cover : ""
            sourceSize: Qt.size(1200, 1200)
            name: mode.now.album || ""
        }
    }
}
