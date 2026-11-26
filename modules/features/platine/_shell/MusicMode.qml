import Quickshell
import Quickshell.Io
import Quickshell.Wayland
import Quickshell.Services.Mpris
import QtQuick
import NixInfo

// Music mode (Super+P): the playing record as a reader. Cover and liner notes on the left,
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

    readonly property color fg: "#" + NixInfo.palette.fg
    readonly property color dim: Qt.rgba(0xe0 / 255, 0xde / 255, 0xf4 / 255, 0.6)
    readonly property string sans: "Hanken Grotesk"
    readonly property string mono: "IBM Plex Mono"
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
    visible: shown || page.opacity > 0
    onShownChanged: if (shown) keys.forceActiveFocus()

    IpcHandler {
        target: "music"
        function toggle(): void {
            mode.shown = !mode.shown;
        }
    }

    readonly property var player: Mpris.players.values.find(p => p.dbusName === "org.mpris.MediaPlayer2.Feishin") ?? null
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
    property var details: ({})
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
            NumberAnimation {
                duration: mode.calm ? 0 : 220
                easing.type: Easing.OutCubic
            }
        }

        Item {
            id: keys
            focus: true
            Keys.onPressed: event => {
                const p = mode.player;
                if (event.key === Qt.Key_Escape)
                    mode.shown = false;
                else if (!p)
                    return;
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
        Image {
            id: sleeve
            x: 110 * mode.u
            y: 110 * mode.u
            width: 640 * mode.u
            height: width
            source: mode.now.cover ? "file://" + mode.now.cover : ""
            sourceSize: Qt.size(1200, 1200)
            fillMode: Image.PreserveAspectCrop
            asynchronous: true
        }
        PlainText {
            x: sleeve.x + 4 * mode.u
            y: sleeve.y + sleeve.height + 50 * mode.u
            width: sleeve.width
            text: [mode.now.artist, mode.now.album, mode.now.year].filter(x => x).join("  ·  ")
            elide: Text.ElideRight
            color: mode.dim
            font.family: mode.sans
            font.weight: Font.Bold
            font.pixelSize: 16 * mode.u
            font.letterSpacing: 3.5 * mode.u
            font.capitalization: Font.AllUppercase
        }
        PlainText {
            id: title
            x: sleeve.x
            y: sleeve.y + sleeve.height + 84 * mode.u
            width: sleeve.width + 60 * mode.u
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
            x: sleeve.x + 4 * mode.u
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
        }

        // Right: lyrics, the current line lit and kept a third of the way down.
        PlainText {
            x: 900 * mode.u
            y: 110 * mode.u
            text: "paroles"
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
            visible: mode.lines.length === 0
            text: "pas de paroles pour ce morceau"
            color: Qt.rgba(0xe0 / 255, 0xde / 255, 0xf4 / 255, 0.35)
            font.family: mode.sans
            font.weight: Font.Bold
            font.pixelSize: 40 * mode.u
        }
        ListView {
            id: lyrics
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
            delegate: PlainText {
                id: line
                required property var modelData
                required property int index
                width: lyrics.width
                text: modelData.text
                wrapMode: Text.Wrap
                color: !mode.synced || index === mode.current ? mode.fg : index < mode.current ? Qt.rgba(0xe0 / 255, 0xde / 255, 0xf4 / 255, 0.45) : Qt.rgba(0xe0 / 255, 0xde / 255, 0xf4 / 255, 0.28)
                font.family: mode.sans
                font.weight: Font.Bold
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
}
