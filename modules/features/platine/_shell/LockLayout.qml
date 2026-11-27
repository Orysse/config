import QtQuick
import QtQuick.Effects
import NixInfo

// Layout shared by the lock screen and the greeter: the sharp cover fills the left square,
// the clock, the album and the password bars live in the right column.
Item {
    id: root
    anchors.fill: parent
    property string cover: ""
    property string album: ""
    property string meta: ""
    property string glyph: "\u{f07f5}"
    property color glyphColor: "#" + NixInfo.palette.accent
    property int count: 0
    property color barColor: "#" + NixInfo.palette.fg
    property int beat: 0
    property bool calm: false
    // The playing track: the fil at the top shows the time left (-1: none), grey on pause.
    property bool playing: false
    property real progress: -1
    property color filColor: glyphColor
    // Playback controls under the album line; control(action) is "previous", "toggle" or "next".
    property bool controls: false
    signal control(string action)
    // Darkening veil over the blurred cover: bg0 turned to the album hue on the lock (Wall).
    property color veil: "#" + NixInfo.palette.bg0
    readonly property var heights: [18, 30, 22, 38, 26, 34, 20, 28]
    readonly property bool hasCover: sharp.status === Image.Ready
    readonly property real side: hasCover ? height : 0
    readonly property real u: height / 1200

    function shake() {
        if (!calm)
            shakeAnim.restart();
    }

    FontLoader {
        id: hanken
        source: "file://" + NixInfo.font
    }

    Image {
        id: blurSource
        anchors.fill: parent
        source: root.cover
        sourceSize: Qt.size(240, 150)
        fillMode: Image.PreserveAspectCrop
        visible: false
    }
    MultiEffect {
        anchors.fill: parent
        source: blurSource
        visible: root.hasCover
        blurEnabled: true
        blurMax: 64
        blur: 1.0
        saturation: 0.1
    }
    Rectangle {
        anchors.fill: parent
        color: Qt.rgba(root.veil.r, root.veil.g, root.veil.b, 0.62)
    }
    Image {
        anchors.fill: parent
        source: "file://" + NixInfo.grain
        fillMode: Image.Tile
        opacity: 0.06
    }
    Image {
        id: sharp
        anchors.left: parent.left
        anchors.top: parent.top
        width: root.height
        height: root.height
        source: root.cover
        sourceSize: Qt.size(1200, 1200)
        fillMode: Image.PreserveAspectCrop
        asynchronous: true
        visible: root.hasCover
    }

    // Right column, or the whole screen when there is no cover.
    Item {
        id: column
        x: root.side + 80 * root.u
        width: root.width - x - 64 * root.u
        height: root.height

        PlainText {
            y: 40 * root.u
            text: clock.time
            color: "#" + NixInfo.palette.fg
            font.family: hanken.name
            font.weight: Font.Bold
            font.pixelSize: 220 * root.u
        }
        PlainText {
            id: title
            y: 560 * root.u
            width: column.width
            height: 250 * root.u
            text: root.album
            wrapMode: Text.Wrap
            maximumLineCount: 3
            elide: Text.ElideRight
            fontSizeMode: Text.Fit
            minimumPixelSize: 40
            font.family: hanken.name
            font.weight: Font.Black
            font.pixelSize: 110 * root.u
            font.letterSpacing: -3
            lineHeight: 0.86
            color: "#" + NixInfo.palette.fg
        }
        PlainText {
            y: title.y + title.height + 16 * root.u
            width: column.width
            text: root.meta
            elide: Text.ElideRight
            font.family: "IBM Plex Serif"
            font.italic: true
            font.pixelSize: 26 * root.u
            color: Qt.rgba(0xe0 / 255, 0xde / 255, 0xf4 / 255, 0.75)
        }

        // Music controls (lock only: the greeter has no player). Clicks only: the password field
        // keeps the keyboard.
        Row {
            visible: root.controls
            y: title.y + title.height + 84 * root.u
            spacing: 34 * root.u
            Repeater {
                model: [["\u{f04ae}", "previous"], [root.playing ? "\u{f03e4}" : "\u{f040a}", "toggle"], ["\u{f04ad}", "next"]]
                PlainText {
                    id: control
                    required property var modelData
                    text: modelData[0]
                    color: controlHover.containsMouse ? "#" + NixInfo.palette.fg : Qt.rgba(0xe0 / 255, 0xde / 255, 0xf4 / 255, 0.6)
                    font.family: "Symbols Nerd Font"
                    font.pixelSize: 44 * root.u
                    MouseArea {
                        id: controlHover
                        anchors.fill: parent
                        anchors.margins: -10 * root.u
                        hoverEnabled: true
                        cursorShape: Qt.PointingHandCursor
                        onClicked: root.control(control.modelData[1])
                    }
                }
            }
        }

        // Password: a glyph at rest, one equaliser bar per typed character.
        Item {
            y: 1000 * root.u
            width: column.width
            height: 80 * root.u
            transform: Translate {
                id: shakeX
            }
            SequentialAnimation {
                id: shakeAnim
                NumberAnimation { target: shakeX; property: "x"; to: -14; duration: 40 }
                NumberAnimation { target: shakeX; property: "x"; to: 14; duration: 60 }
                NumberAnimation { target: shakeX; property: "x"; to: -9; duration: 60 }
                NumberAnimation { target: shakeX; property: "x"; to: 9; duration: 60 }
                NumberAnimation { target: shakeX; property: "x"; to: 0; duration: 40 }
            }
            PlainText {
                anchors.verticalCenter: parent.verticalCenter
                visible: root.count === 0
                text: root.glyph
                color: root.glyphColor
                font.family: "Symbols Nerd Font"
                font.pixelSize: 56 * root.u
            }
            Row {
                anchors.verticalCenter: parent.verticalCenter
                spacing: 7 * root.u
                Repeater {
                    model: root.count
                    Rectangle {
                        id: bar
                        required property int index
                        anchors.verticalCenter: parent.verticalCenter
                        width: 8 * root.u
                        radius: 2
                        color: root.barColor
                        height: 0
                        Component.onCompleted: height = 2 * root.u * root.heights[index % 8]
                        // The greeter's login beat: the pattern shifts each beat, high on the downbeat.
                        Connections {
                            target: root
                            function onBeatChanged() {
                                bar.height = 2 * root.u * root.heights[(bar.index * 3 + root.beat * 5) % 8] * (root.beat % 2 ? 0.6 : 1.6);
                            }
                        }
                        Behavior on height {
                            NumberAnimation {
                                duration: root.calm ? 0 : 110
                                easing.type: Easing.OutCubic
                            }
                        }
                    }
                }
            }
        }
    }

    // The fil the equaliser left at the top edge: the played part in the accent (grey on pause).
    Item {
        visible: root.progress >= 0
        width: parent.width
        height: 4
        Rectangle {
            anchors.fill: parent
            color: Qt.rgba(0xe0 / 255, 0xde / 255, 0xf4 / 255, 0.18)
        }
        Rectangle {
            width: parent.width * Math.max(0, Math.min(1, root.progress))
            height: parent.height
            color: root.playing ? root.filColor : Qt.rgba(0xe0 / 255, 0xde / 255, 0xf4 / 255, 0.55)
        }
    }

    QtObject {
        id: clock
        property string time: Qt.formatTime(new Date(), "hh:mm")
    }
    Timer {
        running: root.visible
        interval: 1000
        repeat: true
        triggeredOnStart: true
        onTriggered: clock.time = Qt.formatTime(new Date(), "hh:mm")
    }
}
