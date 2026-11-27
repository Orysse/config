import Quickshell
import Quickshell.Io
import Quickshell.Wayland
import QtQuick
import NixInfo

// The global leader (Super+Space): one key then a letter, like Space in nvim. The keyboard is
// taken at once; which-key shows the letters after 300 ms, as in the player. Escape or any
// other key leaves. The entries (key, desc, run) come from the shell, which owns the targets.
PanelWindow {
    id: leader
    required property string accent
    required property var entries
    property bool calm: false
    property bool shown: false

    WlrLayershell.layer: WlrLayer.Overlay
    WlrLayershell.namespace: "platine-leader"
    WlrLayershell.keyboardFocus: shown ? WlrKeyboardFocus.Exclusive : WlrKeyboardFocus.None
    exclusionMode: ExclusionMode.Ignore
    anchors {
        left: true
        right: true
        bottom: true
    }
    implicitHeight: 260
    color: "transparent"
    mask: Region {}
    visible: shown

    IpcHandler {
        target: "leader"
        function open(): void {
            leader.shown = !leader.shown;
        }
    }
    onShownChanged: {
        whichDelay.stop();
        panel.opacity = 0;
        if (shown) {
            keys.forceActiveFocus();
            whichDelay.start();
            expire.restart();
        }
    }
    Timer {
        id: whichDelay
        interval: leader.calm ? 0 : 300
        onTriggered: panel.opacity = 1
    }
    Timer {
        id: expire
        interval: 6000
        onTriggered: leader.shown = false
    }

    Item {
        id: keys
        anchors.fill: parent
        focus: true
        Keys.onPressed: event => {
            if (!event.text)
                return; // Shift alone (for the capital letters)
            event.accepted = true;
            const hit = leader.entries.find(e => e.key === event.text);
            leader.shown = false;
            if (hit)
                hit.run();
        }
    }

    readonly property real u: (screen ? screen.height : 1200) / 1200
    Rectangle {
        id: panel
        x: 110 * leader.u
        width: parent.width - 2 * x
        anchors.bottom: parent.bottom
        anchors.bottomMargin: 40 * leader.u
        height: flow.implicitHeight + 28 * leader.u
        radius: 6 * leader.u
        color: Qt.rgba(0x19 / 255, 0x17 / 255, 0x24 / 255, 0.94)
        opacity: 0
        Behavior on opacity {
            NumberAnimation {
                duration: leader.calm ? 0 : 120
            }
        }
        Flow {
            id: flow
            x: 18 * leader.u
            y: 14 * leader.u
            width: parent.width - 36 * leader.u
            spacing: 10 * leader.u
            PlainText {
                width: 120 * leader.u
                text: "super ␣"
                color: Qt.rgba(0xe0 / 255, 0xde / 255, 0xf4 / 255, 0.4)
                font.family: "IBM Plex Mono"
                font.pixelSize: 15 * leader.u
            }
            Repeater {
                model: leader.entries
                Row {
                    required property var modelData
                    width: 300 * leader.u
                    spacing: 12 * leader.u
                    PlainText {
                        text: modelData.key
                        color: leader.accent
                        font.family: "IBM Plex Mono"
                        font.weight: Font.Bold
                        font.pixelSize: 15 * leader.u
                    }
                    PlainText {
                        text: modelData.desc
                        color: Qt.rgba(0xe0 / 255, 0xde / 255, 0xf4 / 255, 0.75)
                        font.family: "IBM Plex Mono"
                        font.pixelSize: 15 * leader.u
                    }
                }
            }
        }
    }
}
