import Quickshell
import Quickshell.Io
import Quickshell.Wayland
import Quickshell.Services.Mpris
import Quickshell.Services.UPower
import QtQuick
import NixInfo

// The feuille: a glass sheet that drops from the top edge on Super+B, laid out like liner notes.
// Read only, never takes the keyboard, hides itself after 8 s.
PanelWindow {
    id: sheet
    required property var now
    required property string accent
    property bool calm: false
    required property var columns
    required property var workspaces

    readonly property color fg: "#" + NixInfo.palette.fg
    readonly property color grey: "#" + NixInfo.palette.grey
    readonly property string mono: "IBM Plex Mono"
    property bool shown: false

    WlrLayershell.layer: WlrLayer.Overlay
    WlrLayershell.namespace: "platine-feuille"
    WlrLayershell.keyboardFocus: WlrKeyboardFocus.None
    exclusionMode: ExclusionMode.Ignore
    anchors {
        top: true
        left: true
        right: true
    }
    margins.top: 8
    implicitHeight: 256
    color: "transparent"
    // Position of the glass; the surface exists only while some of it is on screen.
    property real drop: shown ? 0 : -264
    Behavior on drop {
        NumberAnimation {
            duration: sheet.calm ? 0 : (sheet.shown ? 260 : 200)
            easing.type: Easing.OutCubic
        }
    }
    visible: drop > -263.5
    // Blur only under the glass, following it as it slides (ext-background-effect).
    BackgroundEffect.blurRegion: Region {
        item: glass
    }

    IpcHandler {
        target: "feuille"
        function toggle(): void {
            sheet.shown = !sheet.shown;
            if (sheet.shown)
                hideTimer.restart();
        }
    }
    Timer {
        id: hideTimer
        interval: 8000
        onTriggered: sheet.shown = false
    }

    readonly property var player: Mpris.players.values.find(p => p.dbusName === "org.mpris.MediaPlayer2.Feishin") ?? null
    function clock(s) {
        s = Math.max(0, Math.floor(s));
        return Math.floor(s / 60) + ":" + String(s % 60).padStart(2, "0");
    }

    // Machine state, read only while the sheet is open.
    property string now_time: ""
    property var cpuHist: []
    property var cpuPrev: null
    property var netPrev: null
    property string netLine: ""
    FileView {
        id: stat
        path: "/proc/stat"
    }
    FileView {
        id: netdev
        path: "/proc/net/dev"
    }
    Timer {
        running: sheet.visible
        interval: 1000
        repeat: true
        triggeredOnStart: true
        onTriggered: {
            sheet.now_time = Qt.formatTime(new Date(), "hh:mm");
            stat.reload();
            const f = stat.text().split("\n")[0].trim().split(/\s+/).slice(1).map(Number);
            const idle = f[3] + f[4], busy = f.reduce((a, b) => a + b, 0) - idle;
            if (sheet.cpuPrev) {
                const db = busy - sheet.cpuPrev[0], di = idle - sheet.cpuPrev[1];
                sheet.cpuHist = sheet.cpuHist.concat([db / Math.max(1, db + di)]).slice(-8);
            }
            sheet.cpuPrev = [busy, idle];
            netdev.reload();
            let rx = 0, tx = 0, wg = [];
            netdev.text().split("\n").slice(2).forEach(l => {
                const m = l.trim().split(/[:\s]+/);
                if (m.length < 10 || m[0] === "lo")
                    return;
                if (m[0].startsWith("wg"))
                    wg.push(m[0]);
                else {
                    rx += Number(m[1]);
                    tx += Number(m[9]);
                }
            });
            const mib = v => (v / 1048576).toFixed(1).replace(".", ",");
            const rate = sheet.netPrev ? "↓ " + mib(rx - sheet.netPrev[0]) + "  ↑ " + mib(tx - sheet.netPrev[1]) + " MiB/s" : "";
            sheet.netPrev = [rx, tx];
            sheet.netLine = (wg.length ? wg.join(" ") + "    " : "") + rate;
        }
    }
    readonly property string spark: cpuHist.map(v => "▁▂▃▄▅▆▇█"[Math.min(7, Math.floor(v * 8))]).join("")
    readonly property var bat: UPower.displayDevice
    readonly property string batLine: bat.ready ? "batterie " + Math.round(bat.percentage * 100) + " %" : ""
    readonly property bool batLow: bat.ready && UPower.onBattery && bat.percentage <= 0.20

    Rectangle {
        id: glass
        width: parent.width
        height: 256
        y: sheet.drop
        // niri blurs what is under the glass (layer rule: xray off).
        color: Qt.rgba(0x19 / 255, 0x17 / 255, 0x24 / 255, sheet.calm ? 1 : 0.70)
        Rectangle {
            anchors.bottom: parent.bottom
            width: parent.width
            height: 1
            color: Qt.rgba(1, 1, 1, 0.08)
        }

        // Zone A: workspace.
        Column {
            x: 64
            y: 28
            width: 560
            spacing: 6
            PlainText {
                text: {
                    const w = sheet.workspaces.find(w => w.is_focused);
                    return w ? (w.name || String(w.idx)) : "";
                }
                color: sheet.fg
                font.pixelSize: 96
                font.weight: Font.Bold
                width: 560
            }
            PlainText {
                text: sheet.workspaces.filter(w => !w.is_focused).map(w => w.name || String(w.idx)).join("    ")
                color: sheet.grey
                font.pixelSize: 18
                width: 560
            }
        }
        PlainText {
            x: 64
            y: 210
            text: "Super+O vue   Super+D lancer   Super+M albums   Super+B fermer"
            color: sheet.grey
            font.family: sheet.mono
            font.pixelSize: 14
        }

        // Zone B: track.
        Row {
            x: 680
            y: 48
            spacing: 24
            Image {
                width: 160
                height: 160
                source: sheet.now.cover ? "file://" + sheet.now.cover : ""
                sourceSize: Qt.size(192, 192)
                fillMode: Image.PreserveAspectCrop
                asynchronous: true
            }
            Column {
                width: 376
                spacing: 6
                PlainText {
                    text: sheet.now.track || "à l'arrêt"
                    color: sheet.fg
                    font.pixelSize: 32
                    font.weight: Font.DemiBold
                    width: 376
                }
                PlainText {
                    text: sheet.now.artist || ""
                    color: sheet.fg
                    font.pixelSize: 18
                    width: 376
                }
                PlainText {
                    text: (sheet.now.album || "") + (sheet.now.year ? ", " + sheet.now.year : "")
                    color: sheet.grey
                    font.pixelSize: 18
                    width: 376
                }
                Item {
                    width: 376
                    height: 18
                    visible: sheet.player !== null && sheet.player.length > 0
                    Rectangle {
                        y: 8
                        width: parent.width
                        height: 2
                        color: Qt.rgba(1, 1, 1, 0.16)
                    }
                    Rectangle {
                        y: 8
                        height: 2
                        width: sheet.player ? parent.width * Math.min(1, sheet.player.position / sheet.player.length) : 0
                        color: sheet.accent
                    }
                }
                PlainText {
                    visible: sheet.player !== null && sheet.player.length > 0
                    text: sheet.player ? sheet.clock(sheet.player.position) + " / " + sheet.clock(sheet.player.length) : ""
                    color: sheet.grey
                    font.family: sheet.mono
                    font.pixelSize: 14
                }
            }
        }
        Timer {
            running: sheet.visible && sheet.player !== null
            interval: 1000
            repeat: true
            onTriggered: sheet.player.positionChanged()
        }

        // Zone C: time and state.
        Column {
            anchors.right: parent.right
            anchors.rightMargin: 64
            y: 20
            width: 560
            spacing: 4
            PlainText {
                anchors.right: parent.right
                text: sheet.now_time
                color: sheet.fg
                font.pixelSize: 96
                font.weight: Font.Bold
            }
            PlainText {
                anchors.right: parent.right
                text: "? homelab   source non branchée"
                color: sheet.grey
                font.family: sheet.mono
                font.pixelSize: 14
            }
            PlainText {
                anchors.right: parent.right
                text: sheet.netLine
                color: sheet.grey
                font.family: sheet.mono
                font.pixelSize: 14
            }
            PlainText {
                anchors.right: parent.right
                text: (sheet.batLow ? "▲ " : "") + "cpu " + sheet.spark + "    " + sheet.batLine
                color: sheet.batLow ? sheet.fg : sheet.grey
                font.family: sheet.mono
                font.pixelSize: 14
            }
        }
    }
}
