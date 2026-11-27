import QtQuick
import NixInfo

// An album cover, or while it is missing (not fetched yet, none at all) a plain sleeve: bg1 and
// the album's initial in faint Hanken Black, so lists keep their rhythm and nothing looks broken.
Item {
    id: sleeve
    property string source: ""
    property string name: ""
    property size sourceSize: Qt.size(300, 300)
    readonly property bool loaded: art.status === Image.Ready

    Rectangle {
        anchors.fill: parent
        visible: !sleeve.loaded
        color: "#" + NixInfo.palette.bg1
        PlainText {
            anchors.centerIn: parent
            text: (sleeve.name.trim()[0] || "·").toUpperCase()
            color: Qt.rgba(0xe0 / 255, 0xde / 255, 0xf4 / 255, 0.18)
            font.family: "Hanken Grotesk"
            font.weight: Font.Black
            font.pixelSize: sleeve.height * 0.5
        }
    }
    Image {
        id: art
        anchors.fill: parent
        source: sleeve.source
        sourceSize: sleeve.sourceSize
        fillMode: Image.PreserveAspectCrop
        asynchronous: true
        visible: sleeve.loaded
    }
}
