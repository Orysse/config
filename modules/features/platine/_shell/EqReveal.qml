import QtQuick
import "Eq.js" as Eq

// Equaliser reveal: a mask of bands for the revealed item (its layer.effect uses `mask`), and the
// fil riding the edge of the bands as one stepped line. fromTop: the bands hang from the top edge
// (feuille); otherwise they rise from the bottom (lock). t: 0 hidden, 1 shown.
Item {
    id: eq
    property real t: 0
    property bool fromTop: false
    property color accent: "white"
    property int count: 48
    property real seed: 1.3
    // Falling (unlock): the bands drop under gravity, the fil still riding their tops.
    property bool falling: false
    readonly property alias mask: mask
    readonly property var h: falling ? Eq.fall(1 - t, count, seed) : Eq.bands(t, count, seed)
    readonly property real bw: width / count

    // The edge of band i, where the fil runs; kept inside the item at both ends.
    function edge(i) {
        const y = fromTop ? h[i] * height : height - h[i] * height;
        return Math.max(2, Math.min(height - 2, y));
    }

    Item {
        id: mask
        anchors.fill: parent
        visible: false
        layer.enabled: true
        Repeater {
            model: eq.count
            Rectangle {
                required property int index
                x: index * eq.bw
                width: eq.bw + 1
                height: eq.h[index] * eq.height
                y: eq.fromTop ? 0 : eq.height - height
                color: "white"
            }
        }
    }

    // The fil: one flat run per band, joined by risers, while the bands move.
    Repeater {
        model: eq.count
        Item {
            required property int index
            readonly property real y0: eq.edge(index)
            readonly property real y1: index + 1 < eq.count ? eq.edge(index + 1) : y0
            visible: eq.t > 0 && eq.t < 1
            Rectangle {
                x: parent.index * eq.bw
                y: parent.y0 - 2
                width: eq.bw + 1
                height: 4
                color: eq.accent
            }
            Rectangle {
                x: (parent.index + 1) * eq.bw - 2
                y: Math.min(parent.y0, parent.y1) - 2
                width: 4
                height: Math.abs(parent.y1 - parent.y0) + 4
                color: eq.accent
            }
        }
    }
}
