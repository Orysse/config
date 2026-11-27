import Quickshell
import Quickshell.Io
import Quickshell.Wayland
import Quickshell.Services.Mpris
import Quickshell.Services.Pipewire
import Quickshell.Services.UPower
import QtQuick
import NixInfo
import "Player.js" as Player
import "Curves.js" as Curves

// The feuille: a sheet that slides from the top edge on Super+B, its fil an oscilloscope on the way.
// Cover, track over the album year, an equaliser that doubles as the progress bar, workspaces;
// time, date and machine state.
// Open, it drives the player: click the bars to seek, Space, arrows, N/P; Escape or Super+B closes.
PanelWindow {
    id: sheet
    required property var now
    required property string accent
    property bool calm: false
    required property var workspaces
    property bool autodj: false
    signal toggleAutodj

    readonly property color fg: "#" + NixInfo.palette.fg
    readonly property color grey: "#" + NixInfo.palette.grey
    readonly property color grey0: "#" + NixInfo.palette.grey0
    readonly property string sans: "Hanken Grotesk"
    readonly property string mono: "IBM Plex Mono"
    // The human voice: what is said or sung, beside the grotesque that structures.
    readonly property string serif: "IBM Plex Serif"
    readonly property string glyphs: "Symbols Nerd Font"
    // Sizes follow the screen width (drawn for 1920).
    // From the screen, not the window: the window width follows visible, which follows u.
    readonly property real u: screen ? screen.width / 1920 : 1
    readonly property real sheetH: 260 * u
    // Text column: from the cover to the clock column.
    readonly property real rightW: 340 * u
    readonly property int nBars: 48
    property bool shown: false
    property int hoverBar: -1
    onShownChanged: {
        if (shown) {
            keys.forceActiveFocus();
        }
    }

    WlrLayershell.layer: WlrLayer.Overlay
    WlrLayershell.namespace: "platine-feuille"
    // Open: the sheet takes the keyboard (Space, arrows, N/P, Escape); closed: never.
    WlrLayershell.keyboardFocus: shown ? WlrKeyboardFocus.Exclusive : WlrKeyboardFocus.None
    exclusionMode: ExclusionMode.Ignore
    anchors {
        top: true
        left: true
        right: true
    }
    // Room under the sheet for the trace to swing; input stays on the sheet only.
    implicitHeight: sheetH + 18 * u
    mask: Region {
        item: glass
    }
    color: "transparent"
    // Position of the sheet: one gesture down, the fil tracing the music on its way (SheetString).
    // The surface exists only while some of the sheet is on screen.
    // travel runs 0 -> 1 in time; the spring turns it into the position.
    // The shell's spring (Curves.js), soft for a full-width sheet; tunable live (ipc anim).
    property real stiffness: Curves.sheetStiffness
    property real travel: shown ? 1 : 0
    Behavior on travel {
        id: travelB
        NumberAnimation {
            duration: sheet.calm ? 0 : ((travelB.targetValue > 0.5) ? Curves.springMs(sheet.stiffness) : Curves.leaveMs)
        }
    }
    readonly property real drop: -(sheetH + 12) * (1 - (shown ? Curves.spring(travel) : 1 - Curves.spring(1 - travel)))
    visible: shown || drop > -sheetH - 11.5

    IpcHandler {
        target: "feuille"
        function toggle(): void {
            sheet.shown = !sheet.shown;
        }
    }

    readonly property var player: Player.pick(Mpris.players.values)
    readonly property bool playing: player !== null && player.playbackState === MprisPlaybackState.Playing
    readonly property real progress: player && player.length > 0 ? Math.min(1, player.position / player.length) : 0
    function clock(s) {
        s = Math.max(0, Math.floor(s));
        return Math.floor(s / 60) + ":" + String(s % 60).padStart(2, "0");
    }
    Timer {
        running: sheet.visible && sheet.player !== null
        interval: 1000
        repeat: true
        onTriggered: sheet.player.positionChanged()
    }

    // Spectrum from cava (PipeWire monitor), only while the sheet is open and music plays.
    property var levels: []
    Process {
        running: sheet.visible && sheet.playing && !sheet.calm
        command: [NixInfo.cava, "-p", NixInfo.cavaConf]
        stdout: SplitParser {
            onRead: data => sheet.levels = data.split(";").slice(0, sheet.nBars).map(Number)
        }
        onRunningChanged: if (!running) sheet.levels = []
    }

    // Machine state, read only while the sheet is open.
    property string now_time: ""
    property string now_date: ""
    property int cpu: 0
    property var cpuPrev: null
    property string ram: ""
    property real ramFrac: 0
    FileView {
        id: stat
        path: "/proc/stat"
    }
    FileView {
        id: meminfo
        path: "/proc/meminfo"
    }
    Timer {
        running: sheet.visible
        interval: 1000
        repeat: true
        triggeredOnStart: true
        onTriggered: {
            const d = new Date();
            sheet.now_time = Qt.formatTime(d, "hh:mm");
            sheet.now_date = d.toLocaleDateString(Qt.locale("fr_FR"), "dddd d MMMM");
            stat.reload();
            const f = stat.text().split("\n")[0].trim().split(/\s+/).slice(1).map(Number);
            const idle = f[3] + f[4], busy = f.reduce((a, b) => a + b, 0) - idle;
            if (sheet.cpuPrev) {
                const db = busy - sheet.cpuPrev[0], di = idle - sheet.cpuPrev[1];
                sheet.cpu = Math.round(100 * db / Math.max(1, db + di));
            }
            sheet.cpuPrev = [busy, idle];
            meminfo.reload();
            const kb = k => Number((meminfo.text().match(new RegExp("^" + k + ":\\s+(\\d+)", "m")) || [0, 0])[1]);
            const total = kb("MemTotal"), used = total - kb("MemAvailable");
            sheet.ram = (used / 1048576).toFixed(1).replace(".", ",") + " Go";
            sheet.ramFrac = used / Math.max(1, total);
        }
    }
    Process {
        id: focusWs
    }

    // Wi-Fi network and VPN tunnels (WireGuard, Tailscale), from NetworkManager while open.
    property string wifi: ""
    property string vpn: ""
    Process {
        id: netInfo
        command: [NixInfo.nmcli, "-t", "-f", "TYPE,STATE,CONNECTION", "device"]
        stdout: StdioCollector {
            onStreamFinished: {
                let wifi = "", vpn = [];
                text.split("\n").forEach(line => {
                    // -t escapes ":" inside values as "\:".
                    const f = line.replace(/\\:/g, "\u0001").split(":").map(s => s.replace(/\u0001/g, ":"));
                    if (f.length < 3 || !f[1].startsWith("connected"))
                        return;
                    if (f[0] === "wifi")
                        wifi = f[2];
                    else if (f[0] === "wireguard" || f[0] === "tun")
                        vpn.push(f[2]);
                });
                sheet.wifi = wifi;
                sheet.vpn = vpn.join(" · ");
            }
        }
    }
    Timer {
        running: sheet.visible
        interval: 5000
        repeat: true
        triggeredOnStart: true
        onTriggered: netInfo.running = true
    }
    readonly property var sink: Pipewire.defaultAudioSink
    PwObjectTracker {
        objects: sheet.sink ? [sheet.sink] : []
    }
    readonly property string volLine: sink && sink.audio ? (sink.audio.muted ? "muet" : String(Math.round(sink.audio.volume * 100))) : "–"
    // Audio outputs: the son gauge names the current one; a click on its value moves to the next.
    // Device names (Bluetooth ones are set by the device) are untrusted: plain text, capped.
    readonly property var sinks: Pipewire.nodes.values.filter(n => n.isSink && n.audio && !n.isStream)
    readonly property string sinkName: sink ? (sink.nickname || sink.description || sink.name || "").slice(0, 40) : ""
    function nextSink() {
        if (sinks.length < 2)
            return;
        Pipewire.preferredDefaultAudioSink = sinks[(sinks.indexOf(sink) + 1) % sinks.length];
    }
    readonly property var bat: UPower.displayDevice
    readonly property bool batLow: bat.ready && UPower.onBattery && bat.percentage <= 0.20

    Item {
        id: glass
        width: parent.width
        height: sheet.sheetH
        y: sheet.drop
        clip: true

        Item {
            id: keys
            focus: true
            Keys.onPressed: event => {
                const p = sheet.player;
                if (event.key === Qt.Key_Escape)
                    sheet.shown = false;
                else if (!p)
                    return;
                else if (event.key === Qt.Key_D)
                    sheet.toggleAutodj();
                else if (event.key === Qt.Key_Space && p.canTogglePlaying)
                    p.togglePlaying();
                else if (event.key === Qt.Key_Left && p.canSeek)
                    p.position = Math.max(0, p.position - 10);
                else if (event.key === Qt.Key_Right && p.canSeek)
                    p.position = Math.min(p.length, p.position + 10);
                else if (event.key === Qt.Key_P && p.canGoPrevious)
                    p.previous();
                else if (event.key === Qt.Key_N && p.canGoNext)
                    p.next();
                else
                    return;
                event.accepted = true;
            }
        }

        // The blurred cover is pinned to the screen: only the sheet's edge moves over it.
        Backdrop {
            y: -glass.y
            width: sheet.width
            height: sheet.screen ? sheet.screen.height : sheet.sheetH
            cover: sheet.now.cover || ""
            calm: sheet.calm
            veilAlpha: 0.35
        }

        Sleeve {
            id: cover
            width: sheet.sheetH
            height: sheet.sheetH
            source: sheet.now.cover ? "file://" + sheet.now.cover : ""
            sourceSize: Qt.size(512, 512)
            name: sheet.now.album || ""
        }

        // Track, over the album year.
        Item {
            // The sleeve (cover or placeholder) always holds its place.
            x: sheet.sheetH + 36 * sheet.u
            width: sheet.width - x - sheet.rightW - 90 * sheet.u
            height: sheet.sheetH
            PlainText {
                y: 14 * sheet.u
                text: sheet.now.year ? String(sheet.now.year) : ""
                color: Qt.rgba(0xe0 / 255, 0xde / 255, 0xf4 / 255, 0.06)
                font.family: sheet.sans
                font.weight: Font.Black
                font.pixelSize: 170 * sheet.u
                font.letterSpacing: -10 * sheet.u
            }
            PlainText {
                y: 30 * sheet.u
                width: parent.width
                text: sheet.now.track || "à l'arrêt"
                // Long names shrink to fit first; only absurd ones get cut.
                elide: Text.ElideRight
                fontSizeMode: Text.HorizontalFit
                minimumPixelSize: 30 * sheet.u
                color: sheet.fg
                font.family: sheet.sans
                font.weight: Font.Bold
                font.pixelSize: 54 * sheet.u
                font.letterSpacing: -1.5 * sheet.u
            }
            PlainText {
                y: 98 * sheet.u
                x: 2 * sheet.u
                width: parent.width
                text: [sheet.now.artist, sheet.now.album].filter(x => x).join("  ·  ")
                elide: Text.ElideRight
                fontSizeMode: Text.HorizontalFit
                minimumPixelSize: 10 * sheet.u
                color: sheet.grey
                font.family: sheet.serif
                font.italic: true
                font.pixelSize: 16 * sheet.u
            }
            // Equaliser and progress bar in one: played bars in the accent, the rest dimmed.
            Row {
                id: eq
                x: 2 * sheet.u
                y: 126 * sheet.u
                height: 60 * sheet.u
                spacing: 4 * sheet.u
                Repeater {
                    model: sheet.nBars
                    Rectangle {
                        required property int index
                        anchors.verticalCenter: parent.verticalCenter
                        width: 5 * sheet.u
                        radius: 2
                        // cava levels while playing; a still pattern otherwise.
                        height: (4 + (sheet.levels.length ? sheet.levels[index] * 0.56 : [4, 8, 5, 10, 6, 9, 4, 7][index % 8])) * sheet.u
                        color: index === sheet.hoverBar ? sheet.fg : index < Math.floor(sheet.nBars * sheet.progress) ? sheet.accent : Qt.rgba(0xe0 / 255, 0xde / 255, 0xf4 / 255, 0.28)
                        Behavior on height {
                            NumberAnimation {
                                duration: 90
                                easing.type: Easing.OutCubic
                            }
                        }
                    }
                }
            }
            // Click a bar to seek there; the hovered bar lights up.
            MouseArea {
                x: eq.x
                y: eq.y
                width: eq.width
                height: eq.height
                enabled: sheet.player !== null && sheet.player.canSeek && sheet.player.length > 0
                hoverEnabled: true
                cursorShape: enabled ? Qt.PointingHandCursor : Qt.ArrowCursor
                onPositionChanged: mouse => sheet.hoverBar = Math.floor(mouse.x / width * sheet.nBars)
                onExited: sheet.hoverBar = -1
                onClicked: mouse => sheet.player.position = Math.max(0, Math.min(1, mouse.x / width)) * sheet.player.length
            }
            Row {
                x: eq.x + eq.width + 24 * sheet.u
                y: eq.y + eq.height / 2 - height / 2
                spacing: 14 * sheet.u
                visible: sheet.player !== null
                PlainText {
                    anchors.verticalCenter: parent.verticalCenter
                    text: sheet.player && sheet.player.length > 0 ? sheet.clock(sheet.player.position) + " / " + sheet.clock(sheet.player.length) : ""
                    color: sheet.grey
                    font.family: sheet.mono
                    font.pixelSize: 14 * sheet.u
                }
                Repeater {
                    // Previous, play/pause, next.
                    model: [
                        ["\u{f04ae}", () => sheet.player.previous(), sheet.player && sheet.player.canGoPrevious],
                        [sheet.playing ? "\u{f03e4}" : "\u{f040a}", () => sheet.player.togglePlaying(), sheet.player && sheet.player.canTogglePlaying],
                        ["\u{f04ad}", () => sheet.player.next(), sheet.player && sheet.player.canGoNext]
                    ]
                    PlainText {
                        id: btn
                        required property var modelData
                        anchors.verticalCenter: parent.verticalCenter
                        text: modelData[0]
                        color: !modelData[2] ? "#" + NixInfo.palette.bg3 : press.containsMouse ? sheet.fg : sheet.grey
                        font.family: sheet.glyphs
                        font.pixelSize: 22 * sheet.u
                        MouseArea {
                            id: press
                            anchors.fill: parent
                            anchors.margins: -6 * sheet.u
                            enabled: !!btn.modelData[2]
                            hoverEnabled: true
                            cursorShape: Qt.PointingHandCursor
                            onClicked: btn.modelData[1]()
                        }
                    }
                }
                // AutoDJ switch: lit in the accent when on.
                PlainText {
                    anchors.verticalCenter: parent.verticalCenter
                    text: "autodj"
                    color: sheet.autodj ? sheet.accent : djPress.containsMouse ? sheet.fg : sheet.grey
                    font.family: sheet.sans
                    font.weight: Font.Bold
                    font.pixelSize: 11 * sheet.u
                    font.letterSpacing: 2 * sheet.u
                    font.capitalization: Font.AllUppercase
                    MouseArea {
                        id: djPress
                        anchors.fill: parent
                        anchors.margins: -6 * sheet.u
                        hoverEnabled: true
                        cursorShape: Qt.PointingHandCursor
                        onClicked: sheet.toggleAutodj()
                    }
                }
            }
            Row {
                y: 204 * sheet.u
                x: 2 * sheet.u
                spacing: 20 * sheet.u
                Repeater {
                    model: sheet.workspaces
                    PlainText {
                        id: ws
                        required property var modelData
                        required property int index
                        // niri always keeps an empty workspace last: shown as "+".
                        text: index === sheet.workspaces.length - 1 && modelData.active_window_id === null && !modelData.name ? "+" : (modelData.name || String(modelData.idx))
                        // Inactive ones in a translucent fg: bg3 vanished on light covers.
                        color: modelData.is_focused ? sheet.fg : wsHover.containsMouse ? sheet.grey : Qt.rgba(0xe0 / 255, 0xde / 255, 0xf4 / 255, 0.42)
                        font.family: sheet.sans
                        font.weight: Font.Bold
                        font.pixelSize: 24 * sheet.u
                        Rectangle {
                            visible: ws.modelData.is_focused
                            anchors.top: parent.bottom
                            anchors.topMargin: 2 * sheet.u
                            width: parent.width
                            height: 3 * sheet.u
                            radius: 3
                            color: sheet.accent
                        }
                        // Click: go to that workspace (the fil does its lap) and close the sheet.
                        MouseArea {
                            id: wsHover
                            anchors.fill: parent
                            anchors.margins: -8 * sheet.u
                            hoverEnabled: true
                            cursorShape: Qt.PointingHandCursor
                            onClicked: {
                                focusWs.command = [NixInfo.niri, "msg", "action", "focus-workspace", String(ws.modelData.idx)];
                                focusWs.running = true;
                                sheet.shown = false;
                            }
                        }
                    }
                }
            }
        }

        // Time and date.
        Column {
            anchors.right: parent.right
            anchors.rightMargin: 48 * sheet.u
            y: 14 * sheet.u
            spacing: 2 * sheet.u
            PlainText {
                anchors.right: parent.right
                text: sheet.now_time
                color: sheet.fg
                font.family: sheet.sans
                font.weight: Font.Medium
                font.pixelSize: 96 * sheet.u
                font.letterSpacing: -2 * sheet.u
            }
            PlainText {
                anchors.right: parent.right
                anchors.rightMargin: 6 * sheet.u
                text: sheet.now_date
                color: sheet.grey
                font.family: sheet.sans
                font.weight: Font.Bold
                font.pixelSize: 13 * sheet.u
                font.letterSpacing: 2.5 * sheet.u
                font.capitalization: Font.AllUppercase
            }
        }
        // Machine state: small gauges (label, value, a hairline meter; text-only ones have none).
        Row {
            anchors.right: parent.right
            anchors.rightMargin: 50 * sheet.u
            y: 196 * sheet.u
            spacing: 28 * sheet.u
            Repeater {
                model: [
                    ["son" + (sheet.sinkName ? " · " + sheet.sinkName : ""), sheet.volLine, sheet.sink && sheet.sink.audio && !sheet.sink.audio.muted ? sheet.sink.audio.volume : 0, false],
                    ["batterie", sheet.bat.ready ? Math.round(sheet.bat.percentage * 100) + " %" : "–", sheet.bat.ready ? sheet.bat.percentage : 0, sheet.batLow],
                    ["cpu", sheet.cpu + " %", sheet.cpu / 100, false],
                    ["mémoire", sheet.ram, sheet.ramFrac, false],
                    ["wi-fi", sheet.wifi || "hors ligne", -1, false],
                    ["vpn", sheet.vpn || "aucun", -1, false]
                ]
                Column {
                    id: gauge
                    required property var modelData
                    readonly property color tone: modelData[3] ? "#" + NixInfo.palette.red : sheet.fg
                    spacing: 5 * sheet.u
                    PlainText {
                        text: gauge.modelData[0]
                        width: Math.min(implicitWidth, 180 * sheet.u)
                        elide: Text.ElideRight
                        color: sheet.grey0
                        font.family: sheet.sans
                        font.weight: Font.Bold
                        font.pixelSize: 10 * sheet.u
                        font.letterSpacing: 2 * sheet.u
                        font.capitalization: Font.AllUppercase
                    }
                    PlainText {
                        text: gauge.modelData[1]
                        // Network names are untrusted text: plain, and capped in width.
                        width: Math.min(implicitWidth, 180 * sheet.u)
                        elide: Text.ElideRight
                        color: gauge.tone
                        font.family: sheet.sans
                        font.weight: Font.Medium
                        font.pixelSize: 18 * sheet.u
                        MouseArea {
                            anchors.fill: parent
                            enabled: gauge.modelData[0].startsWith("son") && sheet.sinks.length > 1
                            cursorShape: enabled ? Qt.PointingHandCursor : Qt.ArrowCursor
                            onClicked: sheet.nextSink()
                        }
                    }
                    Rectangle {
                        visible: gauge.modelData[2] >= 0
                        width: 60 * sheet.u
                        height: 2 * sheet.u
                        color: Qt.rgba(0xe0 / 255, 0xde / 255, 0xf4 / 255, 0.16)
                        Rectangle {
                            width: parent.width * Math.max(0, Math.min(1, gauge.modelData[2]))
                            height: parent.height
                            color: gauge.tone
                        }
                    }
                }
            }
        }
    }

    // The fil rides the sheet's bottom edge, whole (no focused column).
    // The fil on the sheet's bottom edge: an oscilloscope of the music on the way down, flat once
    // the sheet is in place.
    SheetString {
        y: glass.y + sheet.sheetH - height / 2 - 2
        width: parent.width
        u: sheet.u
        accent: sheet.accent
        levels: sheet.levels
        progress: 1 + sheet.drop / (sheet.sheetH + 12)
    }
}
