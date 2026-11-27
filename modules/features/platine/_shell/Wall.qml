import Quickshell
import Quickshell.Io
import Quickshell.Wayland
import QtQuick
import QtQuick.Effects
import NixInfo
import "Curves.js" as Curves
import "Accent.js" as Accent

// Wallpaper layer: the playing album as a poster (blurred cover, title, sleeve).
PanelWindow {
    id: root
    required property var modelData
    screen: modelData

    WlrLayershell.layer: WlrLayer.Background
    WlrLayershell.namespace: "platine-wall"
    exclusionMode: ExclusionMode.Ignore
    anchors {
        top: true
        bottom: true
        left: true
        right: true
    }
    color: "#" + NixInfo.palette.bg0

    property var now: ({})
    property string coverUrl: now.cover ? "file://" + now.cover : ""
    // What the poster shows: switched a frame after the old poster has been frozen underneath,
    // so a new album dissolves over the previous one instead of coming up from black.
    property string shownUrl: ""
    property var shown: ({})
    function swapPoster() {
        if (calm || shownUrl === "") {
            shownUrl = coverUrl;
            shown = now;
            return;
        }
        previous.scheduleUpdate();
        previous.visible = true;
        swap.restart();
    }
    // Same album, next track: the text follows at once.
    // (From now itself: the coverUrl binding may not be updated yet when this runs.)
    onNowChanged: if ((now.cover ? "file://" + now.cover : "") === shownUrl) shown = now
    Timer {
        id: swap
        interval: 40
        onTriggered: {
            root.shown = root.now;
            root.shownUrl = root.coverUrl;
        }
    }
    property real ceiling: 1
    property string accent: "#" + NixInfo.palette.accent
    // Darkening veil, bg0 turned to the album hue (see Accent.js).
    property string veil: "#" + NixInfo.palette.bg0
    property bool calm: false
    onCalmChanged: publish(accent)

    FileView {
        path: NixInfo.runtime + "/now.json"
        watchChanges: true
        onFileChanged: reload()
        onLoaded: {
            try {
                root.now = JSON.parse(text());
            } catch (e) {
                console.warn("platine: unreadable now.json");
            }
        }
    }


    // The previous poster, frozen, under the new one while it dissolves in.
    ShaderEffectSource {
        id: previous
        anchors.fill: parent
        sourceItem: poster
        live: false
        visible: false
    }
    Item {
        id: poster
        anchors.fill: parent
        visible: root.shownUrl !== ""
        opacity: 0

        Image {
            id: blurSource
            anchors.fill: parent
            source: root.shownUrl
            sourceSize: Qt.size(240, 150)
            fillMode: Image.PreserveAspectCrop
            asynchronous: true
            visible: false
            onStatusChanged: if (status === Image.Ready) fade.restart()
        }
        MultiEffect {
            anchors.fill: parent
            source: blurSource
            blurEnabled: true
            blurMax: 64
            blur: 1.0
            saturation: 0.1
        }
        // Brings the brightest part of the cover down to the ceiling, so text stays legible.
        Rectangle {
            anchors.fill: parent
            color: root.veil
            opacity: 1 - root.ceiling
        }
        Image {
            anchors.fill: parent
            source: "file://" + NixInfo.grain
            fillMode: Image.Tile
            opacity: 0.06
        }
        // Title small at the bottom left, artist and year in spaced capitals above it; the
        // sleeve at the bottom right, its bottom edge on the title's.
        PlainText {
            id: title
            anchors.left: parent.left
            anchors.bottom: parent.bottom
            anchors.leftMargin: 64
            anchors.bottomMargin: 64
            width: parent.width - 520
            text: root.shown.album || ""
            elide: Text.ElideRight
            font.family: "Hanken Grotesk"
            font.weight: Font.Black
            font.pixelSize: 72
            font.letterSpacing: -1.5
            color: "#" + NixInfo.palette.fg
        }
        PlainText {
            anchors.left: title.left
            anchors.leftMargin: 6
            anchors.bottom: title.top
            anchors.bottomMargin: 14
            width: title.width
            text: [root.shown.artist, root.shown.year].filter(x => x).join("  ·  ")
            elide: Text.ElideRight
            font.family: "Hanken Grotesk"
            font.weight: Font.Bold
            font.pixelSize: 18
            font.letterSpacing: 4
            font.capitalization: Font.AllUppercase
            // Body-size text on the wallpaper: fg at 75 % (4.5:1 or better under the ceiling).
            color: Qt.rgba(0xe0 / 255, 0xde / 255, 0xf4 / 255, 0.75)
        }
        Image {
            anchors.right: parent.right
            anchors.bottom: parent.bottom
            anchors.margins: 64
            width: 300
            height: 300
            transform: Translate {
                id: sleeveRise
            }
            source: root.shownUrl
            sourceSize: Qt.size(360, 360)
            fillMode: Image.PreserveAspectCrop
            asynchronous: true
        }
        // The new album dissolves in over the frozen old one, its blur settling from a slight
        // zoom and the sleeve rising into place on the shell's spring.
        ParallelAnimation {
            id: fade
            NumberAnimation { target: poster; property: "opacity"; from: 0; to: 1; duration: root.calm ? 0 : 380; easing.type: Easing.OutCubic }
            NumberAnimation { target: poster; property: "scale"; from: root.calm ? 1 : 1.03; to: 1; duration: root.calm ? 0 : 600; easing.type: Easing.Bezier; easing.bezierCurve: Curves.springCurve }
            NumberAnimation { target: sleeveRise; property: "y"; from: root.calm ? 0 : 40; to: 0; duration: root.calm ? 0 : Curves.sheetMs; easing.type: Easing.Bezier; easing.bezierCurve: Curves.springCurve }
            onFinished: previous.visible = false
        }
    }

    // Accent files for niri and kitty. Only the first screen writes them.
    FileView {
        id: niriAccent
        path: NixInfo.runtime + "/accent.kdl"
        atomicWrites: true
        blockLoading: true
    }
    FileView {
        id: kittyAccent
        path: NixInfo.runtime + "/kitty.conf"
        atomicWrites: true
        blockLoading: true
    }
    Process {
        id: kittyReload
        command: [NixInfo.pkill, "-USR1", "-x", ".kitty-wrapped"]
    }

    function publish(hex) {
        if (Quickshell.screens[0] !== screen || !/^#[0-9a-f]{6}$/.test(hex))
            return;
        niriAccent.setText("layout {\n    focus-ring {\n        active-color \"" + hex + "\"\n    }\n}\n");
        kittyAccent.setText("cursor " + hex + "\nactive_border_color " + hex + "\n" + (calm ? "background_opacity 1.0\n" : ""));
        kittyReload.running = true;
    }

    // A 64x64 sample of the cover gives the accent and the ceiling.
    Canvas {
        id: sampler
        width: 64
        height: 64
        opacity: 0
        property string pending: ""
        onImageLoaded: requestPaint()
        onPaint: {
            if (pending === "" || !isImageLoaded(pending))
                return;
            const ctx = getContext("2d");
            ctx.drawImage(pending, 0, 0, 64, 64);
            const r = Accent.analyse(ctx.getImageData(0, 0, 64, 64).data, NixInfo.palette);
            root.ceiling = r.ceiling;
            root.veil = r.veil;
            root.accent = r.accent;
            root.publish(r.accent);
            console.info("platine-contrast album=" + root.now.album_id + " accent=" + r.accent
                + " fallback=" + r.fallback + " ceiling=" + r.ceiling.toFixed(3)
                + " bg0=" + r.contrastBg0.toFixed(2));
        }
    }

    onCoverUrlChanged: {
        swapPoster();
        if (coverUrl === "")
            return;
        sampler.pending = coverUrl;
        sampler.loadImage(coverUrl);
        if (sampler.isImageLoaded(coverUrl))
            sampler.requestPaint();
    }
}
