import QtQuick
import QtQuick.Effects
import NixInfo

// The shell's glass: bg0, the playing cover blurred, a veil, grain. Calm mode drops the blur
// and makes the veil opaque.
Item {
    id: backdrop
    property string cover: ""
    property bool calm: false
    property color veil: "#" + NixInfo.palette.bg0
    property real veilAlpha: 0.45
    property real saturation: 0.35
    property real brightness: -0.25

    Rectangle {
        anchors.fill: parent
        color: "#" + NixInfo.palette.bg0
    }
    Image {
        id: source
        anchors.fill: parent
        source: backdrop.cover ? "file://" + backdrop.cover : ""
        sourceSize: Qt.size(240, 150)
        fillMode: Image.PreserveAspectCrop
        visible: false
    }
    MultiEffect {
        anchors.fill: parent
        source: source
        visible: source.status === Image.Ready && !backdrop.calm
        blurEnabled: true
        blurMax: 64
        blur: 1.0
        saturation: backdrop.saturation
        brightness: backdrop.brightness
    }
    Rectangle {
        anchors.fill: parent
        color: Qt.rgba(backdrop.veil.r, backdrop.veil.g, backdrop.veil.b, backdrop.calm ? 1 : backdrop.veilAlpha)
    }
    Image {
        anchors.fill: parent
        source: "file://" + NixInfo.grain
        fillMode: Image.Tile
        opacity: 0.07
    }
}
