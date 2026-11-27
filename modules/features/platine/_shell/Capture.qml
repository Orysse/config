import Quickshell
import Quickshell.Io
import Quickshell.Wayland
import QtQuick
import QtQuick.Effects
import NixInfo
import "Curves.js" as Curves

// Screenshot card: niri takes the shot (Super+S, Print) and copies it; on its ScreenshotCaptured
// event a card drops from the fil at the top right with the picture, the piece of fil glinting.
// Click opens it in satty to annotate; it goes back up into the fil after 5 s.
PanelWindow {
    id: capture
    required property string accent
    property bool calm: false
    readonly property string sans: "Hanken Grotesk"
    readonly property string mono: "IBM Plex Mono"
    readonly property int cardW: 420

    // Path written by niri (screenshot-path); empty when it only copied to the clipboard.
    property string path: ""
    property bool shown: false
    function show(p) {
        path = typeof p === "string" && p.startsWith("/") ? p : "";
        shown = true;
        hideTimer.restart();
        if (!calm) {
            shineAnim.restart();
            exposeAnim.restart();
        }
    }
    property real expose: 0
    NumberAnimation {
        id: exposeAnim
        target: capture
        property: "expose"
        from: 0.75
        to: 0
        duration: 1100
        easing.type: Easing.OutCubic
    }

    WlrLayershell.layer: WlrLayer.Overlay
    WlrLayershell.namespace: "platine-capture"
    WlrLayershell.keyboardFocus: WlrKeyboardFocus.None
    exclusionMode: ExclusionMode.Ignore
    anchors {
        top: true
        right: true
    }
    margins.top: 12
    margins.right: 16
    implicitWidth: cardW
    implicitHeight: card.height
    color: "transparent"
    property real drop: shown ? 0 : -card.height - 8
    Behavior on drop {
        id: dropB
        // A very soft spring: out of the fil like a print out of the slot. Leave like the rest.
        NumberAnimation {
            duration: capture.calm ? 0 : ((dropB.targetValue > -1) ? Curves.springMs(150) : Curves.leaveMs)
            easing.type: Easing.Bezier
            easing.bezierCurve: Curves.springCurve
        }
    }
    // Mapped as soon as it opens, so the whole drop is seen.
    visible: shown || drop > -card.height - 7.5

    Timer {
        id: hideTimer
        interval: 5000
        onTriggered: capture.shown = false
    }
    Process {
        id: opener
    }

    Item {
        id: card
        y: capture.drop
        width: capture.cardW
        height: shot.visible ? shot.height + 64 : 64
        clip: true

        Rectangle {
            anchors.fill: parent
            color: "#" + NixInfo.palette.bg1
        }
        Image {
            id: shot
            y: 4
            width: parent.width
            height: visible ? width * implicitHeight / Math.max(1, implicitWidth) : 0
            source: capture.path ? "file://" + capture.path : ""
            sourceSize.width: capture.cardW * 2
            fillMode: Image.PreserveAspectFit
            cache: false
            visible: status === Image.Ready
            // Fresh from the print: overexposed, then settling.
            layer.enabled: capture.expose > 0
            layer.effect: MultiEffect {
                brightness: capture.expose
                contrast: -0.4 * capture.expose
            }
        }
        Image {
            anchors.fill: parent
            source: "file://" + NixInfo.grain
            fillMode: Image.Tile
            opacity: 0.08
        }

        // The piece of fil on top, in white for the shutter, then the accent.
        Rectangle {
            width: parent.width
            height: 4
            color: capture.accent
            Rectangle {
                id: shine
                property real at: 1
                visible: at < 1
                x: -width + (parent.width + width) * at
                width: 160
                height: 4
                gradient: Gradient {
                    orientation: Gradient.Horizontal
                    GradientStop { position: 0; color: "transparent" }
                    GradientStop { position: 0.5; color: "white" }
                    GradientStop { position: 1; color: "transparent" }
                }
                SequentialAnimation on at {
                    id: shineAnim
                    running: false
                    PauseAnimation { duration: 200 }
                    NumberAnimation { from: 0; to: 1; duration: 520; easing.type: Easing.OutQuad }
                }
            }
        }

        PlainText {
            x: 20
            y: shot.y + shot.height + 14
            text: "capture  ·  copiée"
            color: Qt.rgba(1, 1, 1, 0.55)
            font.family: capture.sans
            font.weight: Font.Bold
            font.pixelSize: 11
            font.letterSpacing: 2.2
            font.capitalization: Font.AllUppercase
        }
        PlainText {
            x: 20
            y: shot.y + shot.height + 32
            width: parent.width - 40
            visible: capture.path !== ""
            text: capture.path.split("/").pop()
            elide: Text.ElideMiddle
            color: Qt.rgba(0xe0 / 255, 0xde / 255, 0xf4 / 255, 0.72)
            font.family: capture.mono
            font.pixelSize: 12
        }

        MouseArea {
            anchors.fill: parent
            hoverEnabled: true
            cursorShape: capture.path ? Qt.PointingHandCursor : Qt.ArrowCursor
            // Hovering keeps it; leaving restarts the countdown.
            onContainsMouseChanged: containsMouse ? hideTimer.stop() : hideTimer.restart()
            onClicked: {
                if (capture.path) {
                    opener.command = [NixInfo.niri, "msg", "action", "spawn", "--", NixInfo.captureEdit, capture.path];
                    opener.running = true;
                }
                capture.shown = false;
            }
        }
    }
}
