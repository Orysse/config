import Quickshell
import Quickshell.Wayland
import Quickshell.Services.Mpris
import Quickshell.Services.UPower
import QtQuick
import NixInfo
import "Player.js" as Player

// The fil: 8 px at the top edge. Columns of the active workspace (focused one in the accent),
// track progress, and one "attention" corner. No text.
PanelWindow {
    id: fil
    required property var modelData
    required property var columns
    required property string accent
    property bool calm: false
    screen: modelData
    // While the feuille is open, the fil rides at its bottom edge instead (exclusive zone kept);
    // the track line stays: it is about the music, not the workspace.
    property bool lowered: false
    // The columns band hides under the workspace lap; the lap ends drawn exactly like it.
    property real traceCover: 0
    property real presence: lowered || traceCover > 0 ? 0 : 1

    WlrLayershell.layer: WlrLayer.Top
    WlrLayershell.namespace: "platine-fil"
    anchors {
        top: true
        left: true
        right: true
    }
    implicitHeight: 8
    exclusiveZone: 8
    color: "transparent"

    readonly property bool primary: Quickshell.screens[0] === screen
    readonly property real total: columns.reduce((a, c) => a + c.width, 0)
    readonly property var player: Player.pick(Mpris.players.values)
    readonly property bool playing: player !== null && player.playbackState === MprisPlaybackState.Playing
    readonly property real battery: UPower.displayDevice.ready ? UPower.displayDevice.percentage : 1
    readonly property bool discharging: UPower.onBattery

    // Neighbouring workspace: the columns band slides one notch, from the side it comes from.
    function nudge(dir) {
        if (calm)
            return;
        nudgeAnim.stop();
        bandShift.x = dir * 80;
        fil.nudgeFade = 0;
        nudgeAnim.start();
        streakAnim.from = dir > 0 ? -streak.width : fil.width;
        streakAnim.to = dir > 0 ? fil.width : -streak.width;
        streakAnim.restart();
    }
    property real nudgeFade: 1
    ParallelAnimation {
        id: nudgeAnim
        NumberAnimation { target: bandShift; property: "x"; to: 0; duration: 250; easing.type: Easing.OutCubic }
        NumberAnimation { target: fil; property: "nudgeFade"; to: 1; duration: 200; easing.type: Easing.OutCubic }
    }

    // Columns band (y 0-3): widths proportional to niri's columns, 3 px gaps.
    Row {
        opacity: fil.presence * fil.nudgeFade
        transform: Translate {
            id: bandShift
        }
        x: 0
        y: 0
        spacing: 3
        Repeater {
            model: fil.columns
            Rectangle {
                required property var modelData
                height: 4
                width: Math.max(6, (fil.width - 3 * (fil.columns.length - 1)) * modelData.width / fil.total)
                color: modelData.focused ? fil.accent : Qt.rgba(1, 1, 1, 0.18)
                Behavior on color { ColorAnimation { duration: fil.calm ? 0 : 120 } }
            }
        }
    }
    // Empty workspace: a faint full-width line, proof the fil exists.
    Rectangle {
        visible: fil.columns.length === 0
        opacity: fil.presence
        width: parent.width
        height: 2
        color: Qt.rgba(1, 1, 1, 0.18)
    }

    // Track line (y 6-7), primary screen only, nothing at all when nothing plays. During the
    // workspace lap the fil pushes it off the screen and brings it back (trackX from Trace).
    property real trackX: 0
    Item {
        visible: fil.primary && fil.player !== null && fil.player.length > 0
        y: 6
        x: fil.trackX
        // Stops short of the right end, where the battery corner lights up.
        width: parent.width - 24
        height: 2
        Rectangle { anchors.fill: parent; color: Qt.rgba(1, 1, 1, 0.16) }
        Rectangle {
            height: 2
            width: fil.player ? parent.width * Math.min(1, fil.player.position / fil.player.length) : 0
            color: fil.playing ? fil.accent : Qt.rgba(1, 1, 1, 0.45)
        }
    }
    Timer {
        running: fil.playing
        interval: 1000
        repeat: true
        onTriggered: fil.player.positionChanged()
    }

    // Attention corner: battery for now; homelab alerts once the alert API is known.
    Rectangle {
        anchors.right: parent.right
        width: 16
        height: fil.discharging && fil.battery <= 0.10 ? 8 : 2
        y: fil.discharging && fil.battery <= 0.10 ? 0 : 6
        visible: fil.discharging && fil.battery <= 0.20
        color: fil.battery <= 0.10 ? "#" + NixInfo.palette.red : "#" + NixInfo.palette.yellow
    }

    // Screen capture under way (screencast, window cast, screencopy): a red corner on the left.
    property bool casting: false
    Rectangle {
        visible: fil.casting
        width: 24
        height: 8
        color: "#" + NixInfo.palette.red
    }

    // The neighbour step also sends a glint along the fil, in the direction of travel.
    Rectangle {
        id: streak
        visible: streakAnim.running
        width: fil.width * 0.28
        height: 4
        gradient: Gradient {
            orientation: Gradient.Horizontal
            GradientStop { position: 0; color: "transparent" }
            GradientStop { position: 0.5; color: "white" }
            GradientStop { position: 1; color: "transparent" }
        }
    }
    NumberAnimation {
        id: streakAnim
        target: streak
        property: "x"
        duration: 380
        easing.type: Easing.OutCubic
    }
}
