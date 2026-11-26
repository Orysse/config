import Quickshell
import Quickshell.Io
import Quickshell.Wayland
import QtQuick
import NixInfo

// Volume and brightness: the fil itself turns into the gauge. Its columns melt into one grey
// line, then the accent grows from the left to the level; on hide the gauge splits back into
// the columns. A small label hangs under the right end. Called by osd-volume and osd-brightness.
PanelWindow {
    id: osd
    property string accent: "#" + NixInfo.palette.accent
    property bool calm: false
    // The fil of this screen, to start from and come back to (same layout as Fil.qml).
    required property var columns
    property string kind: "volume"
    property int value: 0
    property bool shown: false

    WlrLayershell.layer: WlrLayer.Overlay
    WlrLayershell.namespace: "platine-osd"
    WlrLayershell.keyboardFocus: WlrKeyboardFocus.None
    exclusionMode: ExclusionMode.Ignore
    anchors {
        top: true
        left: true
        right: true
    }
    implicitHeight: 48
    color: "transparent"
    // Never takes input.
    mask: Region {}
    visible: shown || morph > 0

    IpcHandler {
        target: "osd"
        function show(kind: string, value: int): void {
            osd.kind = kind;
            osd.value = Math.max(0, Math.min(100, value));
            osd.shown = true;
            hide.restart();
        }
    }
    Timer {
        id: hide
        interval: 1200
        onTriggered: osd.shown = false
    }

    // 0: the fil, 1: the gauge.
    property real morph: shown ? 1 : 0
    Behavior on morph {
        NumberAnimation {
            duration: osd.calm ? 0 : 250
            easing.type: Easing.OutCubic
        }
    }
    readonly property real grow: Math.max(0, Math.min(1, (morph - 0.4) / 0.6))
    readonly property real total: columns.reduce((a, c) => a + c.width, 0)
    readonly property real gap: 3 * (1 - morph)

    // The columns, melting: gaps close, the focused accent fades into the grey.
    Rectangle {
        visible: osd.columns.length === 0
        width: parent.width
        height: 2 + 2 * osd.morph
        color: Qt.rgba(1, 1, 1, 0.18)
    }
    Row {
        spacing: osd.gap
        Repeater {
            model: osd.columns
            Item {
                required property var modelData
                width: Math.max(6, (osd.width - osd.gap * (osd.columns.length - 1)) * modelData.width / osd.total)
                height: 4
                Rectangle {
                    anchors.fill: parent
                    color: Qt.rgba(1, 1, 1, 0.18)
                }
                Rectangle {
                    anchors.fill: parent
                    visible: parent.modelData.focused
                    color: osd.accent
                    opacity: 1 - osd.morph
                }
            }
        }
    }
    // The level, growing from the left once the columns have merged.
    Rectangle {
        width: parent.width * osd.value / 100 * osd.grow
        height: 4
        color: osd.accent
        Behavior on width {
            enabled: osd.grow >= 1
            NumberAnimation {
                duration: osd.calm ? 0 : 140
                easing.type: Easing.OutCubic
            }
        }
    }
    Row {
        anchors.right: parent.right
        anchors.rightMargin: 24
        y: 14
        spacing: 10
        opacity: Math.max(0, (osd.morph - 0.5) * 2)
        PlainText {
            anchors.baseline: number.baseline
            text: osd.kind === "volume" ? (osd.value === 0 ? "muet" : "volume") : "lumière"
            color: "#" + NixInfo.palette.grey
            font.family: "Hanken Grotesk"
            font.weight: Font.Bold
            font.pixelSize: 12
            font.letterSpacing: 2.4
            font.capitalization: Font.AllUppercase
        }
        PlainText {
            id: number
            text: osd.value
            color: "#" + NixInfo.palette.fg
            font.family: "Hanken Grotesk"
            font.weight: Font.Bold
            font.pixelSize: 24
        }
    }
}
