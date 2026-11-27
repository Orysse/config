import Quickshell
import Quickshell.Io
import QtQuick
import QtQuick.Shapes
import NixInfo

// The player's visual page (gv): MilkDrop presets ported by hand (Mig 085, Mig 014, Eo.S. + Geiss
// glowsticks v2 02, 444). All four draw the same "glowsticks": sticks turned through five rotations in
// 3D and projected, each frame a zigzag over the last moments. A warp shader pulls the last frame
// through (feedback), a comp shader turns it into the picture. ← → presets, Escape; the rest is the deck's grammar.
Item {
    id: viz
    required property string accent
    property bool calm: false
    property bool shown: false
    signal navigate(string page)

    visible: shown || page.opacity > 0
    onShownChanged: if (shown)
        keys.forceActiveFocus()

    // warp/comp: shader names. drive: what turns the sticks (q1 in the originals). s3, a4, f4, lift:
    // where the glowsticks variants differ. tint: 1 colours the picture with the album's accent.
    readonly property var presets: [
        { name: "mig 085", warp: "warp_glow", comp: "comp_edge", decay: 1, zoom: 0.9999, rot: 0, tint: 0,
            drive: "bass", s3: 3.1, a4: 1.75, f4: 2.3, lift: 0.1 },
        { name: "mig 014", warp: "warp_dither", comp: "comp_edge", decay: 1, zoom: 1.1, rot: 0, tint: 1,
            drive: "volume", s3: 3.1, a4: 1.75, f4: 2.3, lift: 0.1 },
        { name: "glowsticks", warp: "warp_drift", comp: "comp_relief", decay: 0.98, zoom: 1.002, rot: 0.004, tint: 1,
            drive: "time", s3: 3, a4: 0.75, f4: 2, lift: 0 },
        // 444: the sticks stroboscoped into dashes, the screen a grid of mirrored tiles.
        { name: "444", warp: "warp_tiles", comp: "comp_444", decay: 1, zoom: 0.9995, rot: 0.1, tint: 0,
            drive: "treble", s3: 3.1, a4: 1.75, f4: 2.3, lift: 0.1, a1: 1, dash: true }
    ]
    property int preset: 0
    readonly property var p: presets[preset]
    readonly property string status: p.name
    // :vis name
    function pick(name) {
        const i = presets.findIndex(x => x.name.includes(name.toLowerCase()));
        if (i >= 0)
            preset = i;
    }
    function shader(name) {
        return "file://" + NixInfo.shaders + "/" + name + ".frag.qsb";
    }

    // MilkDrop's audio: each band relative to its long average (about 1), and a smoothed copy.
    property var raw: [0, 0, 0]
    property var avg: [0.3, 0.3, 0.3]
    property var att: [0, 0, 0]
    Process {
        running: viz.shown && !viz.calm
        command: [NixInfo.cava, "-p", NixInfo.cavaStereoConf]
        stdout: SplitParser {
            onRead: data => {
                // Stereo: 96 bands per channel.
                const v = data.split(";").slice(0, 192).map(Number);
                if (v.length < 192)
                    return;
                const band = (from, to) => {
                    let s = 0;
                    for (let i = from; i < to; i++)
                        s += v[i] + v[96 + i];
                    return s / (2 * (to - from) * 100);
                };
                viz.raw = [band(0, 8), band(20, 55), band(60, 96)];
            }
        }
        onRunningChanged: if (!running)
            viz.raw = [0, 0, 0]
    }

    // The sticks: two mirrored waves, each cut in chunks so alpha can fall along the trail.
    readonly property int samples: 240
    readonly property int chunks: 8
    property var paths: []
    property real q1: 0
    property real mtime: 0
    property real t: 0
    // 444: treble, mids and volume integrated (its tt, mt, vt), a wandering centre, the mids' phase.
    property real tt: 0
    property real mt: 0
    property real vt: 0
    property point center: Qt.point(0.5, 0.5)
    readonly property real phase: 3 * mt
    readonly property var rates: [0.2 + 0.6 * Math.random(), 0.2 + 0.6 * Math.random(), 0.2 + 0.6 * Math.random(), 0.2 + 0.6 * Math.random()]
    function step(dt) {
        const k = dt * 60, now = [], att = [], avg = [];
        for (let i = 0; i < 3; i++) {
            avg[i] = viz.avg[i] + (Math.max(viz.raw[i], 0.02) - viz.avg[i]) * Math.min(1, dt / 5);
            now[i] = Math.min(3, viz.raw[i] / avg[i]);
            att[i] = viz.att[i] + (now[i] - viz.att[i]) * Math.min(1, dt / 0.2);
        }
        viz.avg = avg;
        viz.att = att;
        viz.t += dt;
        if (p.drive === "treble") {
            viz.tt += dt * now[2];
            viz.mt += dt * now[1];
            viz.vt += dt * (now[0] + now[1] + now[2]) / 3;
            viz.q1 = 1.4 * viz.tt;
            const ti = 2 * viz.vt, r = viz.rates;
            viz.center = Qt.point(0.3 + 0.1 * Math.sin(ti * r[0]) + 0.1 * Math.cos(ti * r[1]), 0.5 + 0.2 * Math.sin(ti * r[2]) + 0.1 * Math.cos(ti * r[3]));
        } else if (p.drive === "bass")
            viz.q1 += k * (0.01 * (now[0] + att[0]) + 0.001 * Math.pow(now[0] + 1, 3));
        else if (p.drive === "volume") {
            const vol = (att[0] + att[1] + att[2]) / 3;
            viz.mtime += k * 0.1 * vol * vol;
            viz.q1 = 0.4 * viz.mtime;
        } else
            viz.q1 = 0.9 * viz.t;
        viz.paths = sticks();
    }
    function sticks() {
        const out = [], n = samples, m = Math.ceil(n / chunks), w = width, h = height;
        const c1 = [0.5 * Math.sin(t) + 0.5, 0.5 * Math.sin(t + 2.1) + 0.5, 0.5 * Math.sin(t + 4.2) + 0.5];
        const c2 = [0.5 * Math.sin(t + 1.1) + 0.5, 0.5 * Math.sin(t + 3.1) + 0.5, 0.5 * Math.sin(t + 5.2) + 0.5];
        for (let wave = 0; wave < 2; wave++) {
            const sign = wave ? -1 : 1, lift = wave ? p.lift : 0;
            for (let c = 0; c < chunks; c++) {
                // segs: the polylines drawn; 444 breaks them where its strobe is off (dashes).
                const segs = [];
                let pts = [];
                for (let i = c * m; i <= Math.min(n - 1, (c + 1) * m); i++) {
                    // The originals' point equations, with their no-op first rotation left out.
                    const s = i / (n - 1), tm = q1 - 0.2 * s, flip = i % 2 === 0 ? 1 : 0;
                    const yq0 = sign * (0.1 * flip + 0.2 * (0.5 * Math.sin(tm) + 0.5) + lift);
                    let a = 8 * tm + (p.a1 || 0);
                    let xp = yq0 * Math.cos(a), yp = -yq0 * Math.sin(a), zp = -0.3;
                    a = 3.14 + 1.5 * Math.sin(2 * tm - 0.5);
                    let xq = xp, yq = yp * Math.sin(a) + zp * Math.cos(a), zq = yp * Math.cos(a) - zp * Math.sin(a);
                    a = -1 + Math.cos(p.s3 * tm + 0.5);
                    xp = xq * Math.sin(a) + yq * Math.cos(a);
                    yp = xq * Math.cos(a) - yq * Math.sin(a);
                    zp = zq - 0.35;
                    a = p.a4 * Math.cos(p.f4 * tm) - 1.05;
                    xq = xp * Math.sin(a) + zp * Math.cos(a);
                    yq = yp;
                    zq = xp * Math.cos(a) - zp * Math.sin(a);
                    a = 0.5 * Math.cos(tm) - 0.5;
                    yp = yq * Math.cos(a) - zq * Math.sin(a);
                    zp = yq * Math.sin(a) + zq * Math.cos(a) + 2;
                    if (p.dash && Math.sin(256 * tm) <= 0) {
                        if (pts.length > 1)
                            segs.push(pts);
                        pts = [];
                        continue;
                    }
                    pts.push(Qt.point((xq / zp + 0.5) * w, (0.5 - 1.3 * yp / zp) * h));
                }
                if (pts.length > 1)
                    segs.push(pts);
                const s = (c + 0.5) / chunks;
                let col;
                if (p.drive === "treble")      // bright, on the second colour cycle
                    col = Qt.rgba(Math.min(1, c2[0] * 1.5), Math.min(1, c2[1] * 1.5), Math.min(1, c2[2] * 1.5), 0.75 * s);
                else if (p.drive === "bass")   // between two slow colour cycles, older brighter
                    col = Qt.rgba((c1[0] + c2[0]) / 2, (c1[1] + c2[1]) / 2, Math.min(1, (c1[2] + c2[2]) / 2 + 0.3 * (1 - s) * (1 - s)), s * s);
                else if (p.drive === "volume") // only one channel survives the warp
                    col = Qt.rgba(1, 1, 1, 1 - s);
                else                           // the relief reads the red channel
                    col = Qt.rgba(0.25, 0, Math.min(1, 0.7 + 0.3 * (1 - s) * (1 - s)), 0.5 * (1 - s));
                out.push({ segs, col });
            }
        }
        return out;
    }

    Item {
        id: page
        anchors.fill: parent
        opacity: viz.shown ? 1 : 0
        Behavior on opacity {
            NumberAnimation {
                duration: viz.calm ? 0 : 300
            }
        }

        Item {
            id: keys
            Keys.onPressed: event => {
                const k = event.key;
                if (k === Qt.Key_Escape)
                    viz.navigate("");
                else if (k === Qt.Key_Question)
                    viz.navigate("search");
                else if (k === Qt.Key_Right || k === Qt.Key_Left) {
                    viz.preset = (viz.preset + (k === Qt.Key_Right ? 1 : viz.presets.length - 1)) % viz.presets.length;
                    nameFade.restart();
                } else
                    return;
                event.accepted = true;
            }
        }

        Rectangle {
            anchors.fill: parent
            color: "#" + NixInfo.palette.bg0
        }

        // Built only while shown: the window is torn down and remade on each Super+P, and the
        // recursive source crashed Quickshell on that (segfault in addToDirtyList at window creation).
        // Rebuilt on a preset change too, so each preset starts from black.
        Loader {
            id: pictureLoader
            anchors.fill: parent
            active: viz.shown
            sourceComponent: picture
        }
        Connections {
            target: viz
            function onPresetChanged() {
                pictureLoader.active = false;
                pictureLoader.active = Qt.binding(() => viz.shown);
            }
        }

        PlainText {
            x: 110 * (viz.height / 1200)
            anchors.bottom: parent.bottom
            anchors.bottomMargin: 56 * (viz.height / 1200)
            text: viz.p.name + "    ← →"
            color: Qt.rgba(0xe0 / 255, 0xde / 255, 0xf4 / 255, 0.6)
            font.family: "IBM Plex Mono"
            font.pixelSize: 14
            opacity: 0
            SequentialAnimation on opacity {
                id: nameFade
                running: viz.shown
                NumberAnimation { to: 1; duration: viz.calm ? 0 : 200 }
                PauseAnimation { duration: 2000 }
                NumberAnimation { to: 0; duration: viz.calm ? 0 : 600 }
            }
        }
    }

    Component {
        id: picture
        Item {
            FrameAnimation {
                running: viz.shown && !viz.calm
                onTriggered: viz.step(Math.min(frameTime, 0.1))
            }
            Item {
                id: wave
                anchors.fill: parent
                Repeater {
                    model: 2 * viz.chunks
                    Shape {
                        required property int index
                        anchors.fill: parent
                        preferredRendererType: Shape.CurveRenderer
                        ShapePath {
                            strokeColor: viz.paths[index] ? viz.paths[index].col : "transparent"
                            strokeWidth: 2
                            fillColor: "transparent"
                            joinStyle: ShapePath.RoundJoin
                            PathMultiline {
                                paths: viz.paths[index] ? viz.paths[index].segs : []
                            }
                        }
                    }
                }
            }
            ShaderEffectSource {
                id: waveSrc
                sourceItem: wave
                hideSource: true
                live: true
            }
            ShaderEffect {
                id: feedback
                anchors.fill: parent
                property var prev: prevSrc
                property var wave: waveSrc
                property real time: viz.t
                property real decay: viz.p.decay
                property real zoom: viz.p.zoom
                property real rot: viz.p.rot
                property point center: viz.center
                property point texel: Qt.point(1 / Math.max(1, width), 1 / Math.max(1, height))
                fragmentShader: viz.shader(viz.p.warp)
            }
            ShaderEffectSource {
                id: prevSrc
                sourceItem: feedback
                recursive: true
                live: true
                hideSource: true
                mipmap: true
            }
            ShaderEffect {
                anchors.fill: parent
                property var src: prevSrc
                property color accent: viz.accent
                property real tint: viz.p.tint
                property point texel: feedback.texel
                property real phase: viz.phase
                fragmentShader: viz.shader(viz.p.comp)
            }
        }
    }
}
