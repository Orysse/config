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
    property int lastIdx: -1
    property bool down: true
    property real t: 0
    onActiveIdxChanged: {
        if (lastIdx >= 0 && activeIdx >= 0 && activeIdx !== lastIdx && !calm) {
            down = activeIdx > lastIdx;
            anim.restart();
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

    // Arrival on the top edge: already the destination fil (columns, gaps, colours).
    Item {
        id: arrival
        readonly property real reach: Math.max(0, Math.min(trace.sw, trace.head - trace.perimeter))
        readonly property real tailTop: Math.max(0, trace.head - trace.sw - trace.perimeter)
        visible: trace.running && reach > 0
        x: trace.down ? trace.sw - reach : tailTop
        width: reach - tailTop
        height: 4
        clip: true
        // Path position of a screen x on the arrival edge.
        function sAt(px) {
            return trace.perimeter + (trace.down ? trace.sw - px : px);
        }
        Rectangle {
            visible: trace.slots.length === 0
            x: -arrival.x
            width: trace.sw
            height: 2
            color: Qt.rgba(1, 1, 1, 0.18)
        }
        Repeater {
            model: trace.slots
            Rectangle {
                id: slot
                required property var modelData
                x: modelData[0] - arrival.x
                width: modelData[1]
                height: 4
                color: modelData[2] ? trace.accent : Qt.rgba(1, 1, 1, 0.18)
                // White wash, only over what is painted (gaps stay empty).
                Rectangle {
                    anchors.fill: parent
                    gradient: Gradient {
                        orientation: Gradient.Horizontal
                        GradientStop { position: 0; color: Qt.rgba(1, 1, 1, trace.whiteAt(arrival.sAt(slot.modelData[0]))) }
                        GradientStop { position: 1; color: Qt.rgba(1, 1, 1, trace.whiteAt(arrival.sAt(slot.modelData[0] + slot.modelData[1]))) }
                    }
                }
            }
        }
    }
}
