import Quickshell
import Quickshell.Io
import Quickshell.Wayland
import QtQuick
import NixInfo

// Volume and brightness indicator, replacing wob. Called by osd-volume and osd-brightness.
PanelWindow {
    id: osd
    property string kind: "volume"
    property int value: 0
    property bool shown: false

    WlrLayershell.layer: WlrLayer.Overlay
    WlrLayershell.namespace: "platine-osd"
    WlrLayershell.keyboardFocus: WlrKeyboardFocus.None
    exclusionMode: ExclusionMode.Ignore
    anchors.bottom: true
    margins.bottom: 88
    implicitWidth: 360
    implicitHeight: 44
    color: "transparent"
    visible: shown || plate.opacity > 0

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

    Rectangle {
        id: plate
        anchors.fill: parent
        radius: 12
        color: Qt.rgba(0x19 / 255, 0x17 / 255, 0x24 / 255, 0.94)
        opacity: osd.shown ? 1 : 0
        Behavior on opacity {
            NumberAnimation {
                duration: 160
            }
        }
        PlainText {
            x: 16
            anchors.verticalCenter: parent.verticalCenter
            width: 40
            text: osd.kind === "volume" ? "vol" : "lum"
            color: "#" + NixInfo.palette.grey
            font.family: "IBM Plex Mono"
            font.pixelSize: 13
        }
        Rectangle {
            x: 60
            anchors.verticalCenter: parent.verticalCenter
            width: parent.width - 120
            height: 4
            radius: 2
            color: Qt.rgba(1, 1, 1, 0.16)
            Rectangle {
                width: parent.width * osd.value / 100
                height: parent.height
                radius: 2
                color: osd.value === 0 ? "#" + NixInfo.palette.grey : osd.kind === "volume" ? "#" + NixInfo.palette.accent : "#" + NixInfo.palette.yellow
                Behavior on width {
                    NumberAnimation {
                        duration: 120
                    }
                }
            }
        }
        PlainText {
            anchors.right: parent.right
            anchors.rightMargin: 16
            anchors.verticalCenter: parent.verticalCenter
            text: osd.value
            color: "#" + NixInfo.palette.fg
            font.family: "IBM Plex Mono"
            font.pixelSize: 13
        }
    }
}
