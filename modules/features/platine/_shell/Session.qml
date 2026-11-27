import Quickshell
import Quickshell.Io
import Quickshell.Wayland
import QtQuick
import NixInfo
import "Curves.js" as Curves
import "Launch.js" as Launch

// Session screen, on the power button: lock, sleep, restart, power off, log out. Drawn like the
// music mode: the blurred cover, then the choices in large type. j/k or arrows, Enter; Escape,
// q or the power button again closes. Locked, the power button just suspends.
// A long press is left to logind (power off), so the button still works with the shell down.
PanelWindow {
    id: session
    required property var now
    required property string accent
    property bool calm: false
    property bool locked: false

    readonly property color fg: "#" + NixInfo.palette.fg
    readonly property color dim: Qt.rgba(0xe0 / 255, 0xde / 255, 0xf4 / 255, 0.32)
    readonly property string sans: "Hanken Grotesk"
    readonly property string mono: "IBM Plex Mono"
    readonly property real u: height / 1200

    readonly property var choices: Launch.sessionActions
    property bool shown: false
    property int selected: 3
    // The choices then arrive one by one, like a tracklist.
    signal arrive()
    onShownChanged: {
        selected = 3;
        if (shown) {
            keys.forceActiveFocus();
            if (!calm)
                arrive();
        }
    }

    Process {
        id: runner
    }
    function run(argv) {
        runner.command = [NixInfo.niri, "msg", "action", "spawn", "--"].concat(argv);
        runner.running = true;
    }
    function choose(i) {
        shown = false;
        run(choices[i].argv);
    }

    IpcHandler {
        target: "session"
        // Readable with: quickshell ipc prop get session locked
        readonly property bool locked: session.locked
        function toggle(): void {
            session.shown = !session.shown;
        }
        function power(): void {
            if (session.locked)
                session.run(["systemctl", "suspend"]);
            else
                session.shown = !session.shown;
        }
    }

    WlrLayershell.layer: WlrLayer.Overlay
    WlrLayershell.namespace: "platine-session"
    WlrLayershell.keyboardFocus: shown ? WlrKeyboardFocus.Exclusive : WlrKeyboardFocus.None
    exclusionMode: ExclusionMode.Ignore
    anchors {
        top: true
        bottom: true
        left: true
        right: true
    }
    color: "transparent"
    visible: shown || session.fader > 0
    property real fader: shown ? 1 : 0
    Behavior on fader {
        id: faderB
        NumberAnimation {
            duration: session.calm ? 0 : ((faderB.targetValue > 0.5) ? 300 : Curves.leaveMs)
        }
    }

    Item {
        id: page
        anchors.fill: parent
        // Down by notches, like a fader pulled to silence (six steps).
        opacity: Math.ceil(session.fader * 6) / 6

        Item {
            id: keys
            Keys.onPressed: event => {
                const k = event.key, n = session.choices.length;
                if (k === Qt.Key_Escape || k === Qt.Key_Q)
                    session.shown = false;
                else if (k === Qt.Key_Return || k === Qt.Key_Enter)
                    session.choose(session.selected);
                else if (k === Qt.Key_Down || k === Qt.Key_J || k === Qt.Key_Tab)
                    session.selected = Math.min(n - 1, session.selected + 1);
                else if (k === Qt.Key_Up || k === Qt.Key_K || k === Qt.Key_Backtab)
                    session.selected = Math.max(0, session.selected - 1);
                else
                    return;
                event.accepted = true;
            }
        }

        Backdrop {
            anchors.fill: parent
            cover: session.now.cover || ""
            calm: session.calm
            veilAlpha: 0.55
            saturation: 0.3
            brightness: -0.4
        }

        Column {
            x: 160 * session.u
            anchors.verticalCenter: parent.verticalCenter
            spacing: 6 * session.u
            PlainText {
                text: "session"
                color: Qt.rgba(0xe0 / 255, 0xde / 255, 0xf4 / 255, 0.55)
                font.family: session.sans
                font.weight: Font.Bold
                font.pixelSize: 16 * session.u
                font.letterSpacing: 3.5 * session.u
                font.capitalization: Font.AllUppercase
                bottomPadding: 24 * session.u
            }
            Repeater {
                model: session.choices
                Item {
                    id: row
                    required property var modelData
                    required property int index
                    readonly property bool sel: index === session.selected
                    width: label.implicitWidth + 60 * session.u
                    height: 104 * session.u
                    property real enter: 1
                    opacity: enter
                    transform: Translate {
                        y: (1 - row.enter) * 16 * session.u
                    }
                    Connections {
                        target: session
                        function onArrive() {
                            row.enter = 0;
                            rowIn.restart();
                        }
                    }
                    SequentialAnimation {
                        id: rowIn
                        PauseAnimation { duration: 260 + row.index * 60 }
                        NumberAnimation { target: row; property: "enter"; to: 1; duration: Curves.rowMs; easing.type: Easing.Bezier; easing.bezierCurve: Curves.springCurve }
                    }
                    // A piece of fil in the accent before the chosen one.
                    Rectangle {
                        x: -60 * session.u
                        anchors.verticalCenter: parent.verticalCenter
                        width: (row.sel ? 36 : 0) * session.u
                        height: 8 * session.u
                        color: session.accent
                        Behavior on width {
                            enabled: !session.calm
                            SpringAnimation {
                                spring: 6
                                damping: 0.35
                                epsilon: 0.3
                            }
                        }
                    }
                    PlainText {
                        id: label
                        anchors.verticalCenter: parent.verticalCenter
                        text: row.modelData.name.toLowerCase()
                        color: row.sel ? session.fg : hover.containsMouse ? Qt.rgba(0xe0 / 255, 0xde / 255, 0xf4 / 255, 0.6) : session.dim
                        font.family: session.sans
                        font.weight: Font.Black
                        font.pixelSize: 88 * session.u
                        font.letterSpacing: -2 * session.u
                        Behavior on color {
                            ColorAnimation {
                                duration: session.calm ? 0 : 140
                            }
                        }
                    }
                    MouseArea {
                        id: hover
                        anchors.fill: parent
                        hoverEnabled: true
                        cursorShape: Qt.PointingHandCursor
                        // Movement, not entering: the screen may open under a still cursor.
                        onPositionChanged: session.selected = row.index
                        onClicked: session.choose(row.index)
                    }
                }
            }
        }

        PlainText {
            anchors.right: parent.right
            anchors.rightMargin: 110 * session.u
            anchors.bottom: parent.bottom
            anchors.bottomMargin: 90 * session.u
            text: "j k  choisir  ·  entrée  valider  ·  échap  fermer"
            color: Qt.rgba(0xe0 / 255, 0xde / 255, 0xf4 / 255, 0.35)
            font.family: session.mono
            font.pixelSize: 15 * session.u
        }
    }
}
