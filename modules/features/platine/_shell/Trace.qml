import Quickshell
import Quickshell.Wayland
import QtQuick
import NixInfo

// Workspace switch: the fil itself does a lap of the screen edges, from the top down one side,
// along the bottom, up the other side and back to the top. A white head leads the line, the
// accent follows. Going down it turns by the left side first, going up by the right.
PanelWindow {
    id: trace
    required property var modelData
    required property int activeIdx
    required property string accent
    // The destination fil, to land on its exact look.
    required property var columns
    property bool calm: false
    screen: modelData

    WlrLayershell.layer: WlrLayer.Overlay
    WlrLayershell.namespace: "platine-trace"
    WlrLayershell.keyboardFocus: WlrKeyboardFocus.None
    exclusionMode: ExclusionMode.Ignore
    anchors {
        top: true
        bottom: true
        left: true
        right: true
    }
    color: "transparent"
    // Never takes input.
    mask: Region {}
    // Kept mapped (empty, no input) so the first frames of a lap are not spent creating it.
    visible: true

    readonly property bool running: anim.running
    signal stepped(int dir)
    // The full lap on demand: entering or leaving the player, a virtual workspace.
    function lap(goingDown) {
        if (calm)
            return;
        down = goingDown;
        anim.restart();
    }
    property int lastIdx: -1
    property bool down: true
    property real t: 0
    onActiveIdxChanged: {
        if (lastIdx >= 0 && activeIdx >= 0 && activeIdx !== lastIdx && !calm) {
            // The full lap is for long jumps; a neighbour only nudges the fil's columns band.
            if (Math.abs(activeIdx - lastIdx) > 1) {
                down = activeIdx > lastIdx;
                anim.restart();
            } else {
                stepped(activeIdx > lastIdx ? 1 : -1);
            }
        }
        lastIdx = activeIdx;
    }

    // Then the lap hands over to the real fil (empty line, columns, track): a crossfade.
    property real cover: 0
    SequentialAnimation {
        id: anim
        PropertyAction { target: trace; property: "cover"; value: 1 }
        NumberAnimation { target: trace; property: "t"; from: 0; to: 1; duration: 700; easing.type: Easing.OutQuad }
        NumberAnimation { target: trace; property: "cover"; from: 1; to: 0; duration: 260; easing.type: Easing.InOutCubic }
    }

    // Geometry of the lap. Path length s runs from the top-right corner: top leftward, left
    // side down, bottom rightward, right side up, then the top again (the arrival). Going up,
    // everything is mirrored. The line is as long as the fil; its first quarter is white.
    readonly property real sw: width
    readonly property real sh: height
    readonly property real perimeter: 2 * sw + 2 * sh
    readonly property real head: sw + t * perimeter
    readonly property real whiteLen: sw / 4
    readonly property real washAlpha: t >= 1 ? cover : 1
    function whiteAt(s) {
        return washAlpha * Math.max(0, Math.min(1, 1 - (head - s) / whiteLen));
    }
    function tone(s) {
        return Qt.tint(accent, Qt.rgba(1, 1, 1, whiteAt(s)));
    }
    // The destination fil laid out like Fil.qml: [x, width, focused] per column.
    readonly property var slots: {
        const cols = columns, total = cols.reduce((a, k) => a + k.width, 0);
        let x = 0;
        return cols.map(k => {
            const w = Math.max(6, (sw - 3 * (cols.length - 1)) * k.width / total);
            const r = [x, w, k.focused];
            x += w + 3;
            return r;
        });
    }

    // The four edges travelled before arriving.
    Repeater {
        model: 4
        Rectangle {
            id: edge
            required property int index
            readonly property bool horizontal: index % 2 === 0
            readonly property real s0: [0, trace.sw, trace.sw + trace.sh, 2 * trace.sw + trace.sh][index]
            readonly property real len: horizontal ? trace.sw : trace.sh
            readonly property real a: Math.max(trace.head - trace.sw, s0)
            readonly property real b: Math.min(trace.head, s0 + len)
            // Offsets of a and b along the edge, then which screen end each one is.
            readonly property real oa: a - s0
            readonly property real ob: b - s0
            // true when s grows toward screen left (top going down) or screen top (right side).
            readonly property bool reversed: horizontal ? (index === 0) === trace.down : index === 3
            // Where the white quarter ends, kept inside the segment.
            readonly property real knee: Math.max(a, Math.min(b, trace.head - trace.whiteLen))
            visible: trace.running && trace.t < 1 && b > a
            x: horizontal ? (index === 0 ? (trace.down ? trace.sw - ob : oa) : (trace.down ? oa : trace.sw - ob)) : ((index === 1) === trace.down ? 0 : trace.sw - 4)
            y: horizontal ? (index === 0 ? 0 : trace.sh - 4) : (index === 1 ? oa : trace.sh - ob)
            width: horizontal ? ob - oa : 4
            height: horizontal ? 4 : ob - oa
            gradient: Gradient {
                orientation: edge.horizontal ? Gradient.Horizontal : Gradient.Vertical
                GradientStop { position: 0; color: trace.tone(edge.reversed ? edge.b : edge.a) }
                GradientStop {
                    position: (edge.reversed ? edge.b - edge.knee : edge.knee - edge.a) / Math.max(1, edge.b - edge.a)
                    color: trace.tone(edge.knee)
                }
                GradientStop { position: 1; color: trace.tone(edge.reversed ? edge.a : edge.b) }
            }
        }
    }

    // Arrival on the top edge, measured as d from the corner the line comes in by.
    // The coloured head stops at the far end of the focused column; past it the fil runs on in
    // grey (no white) and draws the columns not yet reached; then the tail catches up to the
    // near end of the focused column, and the columns it leaves behind take their grey look.
    readonly property var focusD: {
        const f = slots.find(k => k[2]);
        if (!f)
            return [0, 0];
        return down ? [sw - f[0] - f[1], sw - f[0]] : [f[0], f[0] + f[1]];
    }
    readonly property real arrivedD: Math.max(0, Math.min(sw, head - perimeter))
    readonly property real tailD: t >= 1 ? (1 - cover) * focusD[0] : 0
    readonly property real accentEnd: Math.min(arrivedD, focusD[1])
    // White at the moving head only; it dies once the head has stopped on its column.
    readonly property real headWhite: t >= 1 ? 0 : Math.max(0, 1 - Math.max(0, arrivedD - focusD[1]) / whiteLen)
    // Where the track line (x 0, width W - 24 under the fil) sits during the lap: the leaving
    // tail pushes it off the screen, the arriving head brings it back from the other edge.
    readonly property real trackX: {
        const w = sw - 24, tailS = head - sw;
        if (!running || t >= 1)
            return 0;
        if (tailS < sw) {
            const tail = down ? sw - tailS : tailS;
            return down ? Math.min(0, tail - w) : Math.max(0, tail);
        }
        if (head > perimeter) {
            const front = down ? sw - arrivedD : arrivedD;
            return down ? Math.max(0, front) : Math.min(0, front - w);
        }
        return down ? -sw : sw;
    }
    function xOf(d0, d1) {
        return down ? sw - d1 : d0;
    }

    // Destination columns (grey or accent, gaps empty) clipped to [d0, d1].
    component DestRange: Item {
        id: range
        property real d0: 0
        property real d1: 0
        visible: trace.running && d1 > d0
        x: trace.xOf(d0, d1)
        width: Math.max(0, d1 - d0)
        height: 4
        clip: true
        Rectangle {
            visible: trace.slots.length === 0
            x: -range.x
            width: trace.sw
            height: 2
            color: Qt.rgba(1, 1, 1, 0.18)
        }
        Repeater {
            model: trace.slots
            Rectangle {
                required property var modelData
                x: modelData[0] - range.x
                width: modelData[1]
                height: 4
                color: modelData[2] ? trace.accent : Qt.rgba(1, 1, 1, 0.18)
            }
        }
    }
    // Behind the tail, and past the stopped head.
    DestRange {
        d0: 0
        d1: trace.tailD
    }
    DestRange {
        d0: trace.focusD[1]
        d1: trace.arrivedD
    }
    // The coloured fil itself, from the tail to its head.
    Rectangle {
        id: accentRun
        readonly property real d0: trace.tailD
        readonly property real d1: trace.accentEnd
        visible: trace.running && d1 > d0
        x: trace.xOf(d0, d1)
        width: Math.max(0, d1 - d0)
        height: 4
        readonly property real knee: Math.min(1, trace.whiteLen / Math.max(1, width))
        gradient: Gradient {
            orientation: Gradient.Horizontal
            GradientStop { position: 0; color: trace.down ? Qt.tint(trace.accent, Qt.rgba(1, 1, 1, trace.headWhite)) : trace.accent }
            GradientStop { position: trace.down ? accentRun.knee : 1 - accentRun.knee; color: trace.accent }
            GradientStop { position: 1; color: trace.down ? trace.accent : Qt.tint(trace.accent, Qt.rgba(1, 1, 1, trace.headWhite)) }
        }
    }
}
