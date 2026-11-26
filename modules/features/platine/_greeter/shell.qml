import Quickshell
import Quickshell.Io
import Quickshell.Wayland
import Quickshell.Services.Greetd
import QtQuick
import NixInfo

// Greeter, in the lock screen's language: the last album as a poster, equaliser bars for the
// password. A refusal shakes the glyph red; a login makes the bars beat, then greetd starts niri.
ShellRoot {
    PanelWindow {
        id: win
        screen: Quickshell.screens[0]
        WlrLayershell.layer: WlrLayer.Overlay
        WlrLayershell.keyboardFocus: WlrKeyboardFocus.Exclusive
        exclusionMode: ExclusionMode.Ignore
        anchors {
            top: true
            bottom: true
            left: true
            right: true
        }
        color: "#" + NixInfo.palette.bg0

        readonly property color accent: "#" + NixInfo.palette.accent
        property var last: ({})
        // Bars shown: follows the field, kept while PAM answers and during the beat.
        property int count: 0
        property bool busy: false
        property bool refused: false
        property bool prompted: false
        property string pending: ""
        property bool playing: false
        property int beat: 0

        function refuse() {
            busy = false;
            prompted = false;
            pending = "";
            refused = true;
            count = 0;
            layout.shake();
            unred.restart();
            if (Greetd.available)
                Greetd.createSession(NixInfo.user);
        }

        Component.onCompleted: {
            if (Greetd.available)
                Greetd.createSession(NixInfo.user);
            field.forceActiveFocus();
        }

        Connections {
            target: Greetd
            function onAuthMessage(message, error, responseRequired, echoResponse) {
                // Only a hidden prompt (the password) gets an answer; anything else is unexpected.
                if (responseRequired && echoResponse) {
                    Greetd.cancelSession();
                    win.refuse();
                    return;
                }
                if (!responseRequired)
                    return;
                if (win.pending !== "") {
                    Greetd.respond(win.pending);
                    win.pending = "";
                } else {
                    win.prompted = true;
                }
            }
            function onAuthFailure(message) {
                win.refuse();
            }
            function onError(error) {
                console.warn("greeter: " + error);
                win.refuse();
            }
            function onReadyToLaunch() {
                win.playing = true;
                play.start();
            }
        }

        // Eighth notes at 124 BPM; the screen fades on the fifth, the session starts on the seventh.
        Timer {
            id: play
            interval: 242
            repeat: true
            onTriggered: {
                win.beat++;
                if (win.beat === 5)
                    fade.start();
                if (win.beat === 7) {
                    stop();
                    Greetd.launch([NixInfo.session], [], true);
                }
            }
        }

        FileView {
            path: NixInfo.state + "/last.json"
            onLoaded: {
                try {
                    win.last = JSON.parse(text());
                } catch (e) {
                    win.last = {};
                }
            }
        }
        LockLayout {
            id: layout
            cover: "file://" + NixInfo.state + "/cover.jpg"
            album: win.last.album || NixInfo.user
            meta: [win.last.artist, win.last.year, NixInfo.user].filter(x => x).join("  ·  ")
            glyphColor: win.refused ? "#" + NixInfo.palette.red : win.accent
            count: win.count
            barColor: win.playing ? win.accent : "#" + NixInfo.palette.fg
            beat: win.beat
        }
        Timer {
            id: unred
            interval: 800
            onTriggered: win.refused = false
        }

        Secret {
            id: field
            width: 1
            height: 1
            opacity: 0
            focus: true
            enabled: !win.busy && !win.playing
            onTextChanged: if (!win.busy) win.count = text.length
            onAccepted: {
                if (text === "")
                    return;
                win.busy = true;
                const t = text;
                text = "";
                // Outside greetd (a nested test run) nobody can answer: show a refusal.
                if (!Greetd.available)
                    win.refuse();
                else if (win.prompted) {
                    win.prompted = false;
                    Greetd.respond(t);
                } else {
                    win.pending = t;
                }
            }
        }

        Rectangle {
            anchors.fill: parent
            color: "#" + NixInfo.palette.bg0
            opacity: 0
            NumberAnimation on opacity {
                id: fade
                running: false
                to: 1
                duration: 480
            }
        }
    }
}
