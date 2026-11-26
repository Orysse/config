import Quickshell
import Quickshell.Io
import Quickshell.Wayland
import Quickshell.Services.Pam
import QtQuick
import QtQuick.Effects
import NixInfo

// Lock screen (ext-session-lock). If the shell dies while locked, niri keeps the session locked.
// Password and fingerprint run as two PAM conversations; the first success unlocks.
Item {
    id: root
    required property var now
    required property string accent
    property string status: ""
    property bool busy: false
    property bool fingerAvailable: true
    property bool calm: false
    // The glyph lives in each lock surface (its own context): it listens for this.
    signal refused()

    function lockNow() {
        if (lock.locked)
            return;
        root.status = "";
        lock.locked = true;
        root.fingerAvailable = true;
        finger.start();
    }
    function unlock() {
        finger.abort();
        password.abort();
        root.busy = false;
        lock.locked = false;
    }

    IpcHandler {
        target: "lock"
        function lock(): void {
            root.lockNow();
        }
    }

    PamContext {
        id: password
        config: "platine-lock"
        property string pending: ""
        onPamMessage: {
            if (responseRequired) {
                respond(pending);
                pending = "";
            }
        }
        onCompleted: result => {
            root.busy = false;
            if (result === PamResult.Success) {
                root.unlock();
            } else {
                root.status = "refused";
                root.refused();
            }
        }
        onError: {
            root.busy = false;
            pending = "";
        }
    }
    PamContext {
        id: finger
        config: "platine-lock-fingerprint"
        // pam_fprintd retries forever and reports a bad finger as an error message.
        onPamMessage: {
            if (messageIsError && lock.locked) {
                root.status = "refused";
                root.refused();
            }
        }
        // With max-tries=-1 the conversation only ends on success, or when the reader or fprintd goes away.
        onCompleted: result => {
            if (result === PamResult.Success)
                root.unlock();
            else
                root.fingerAvailable = false;
        }
        // No reader or fprintd down: show the password glyph and stop retrying.
        onError: root.fingerAvailable = false
    }

    WlSessionLock {
        id: lock
        WlSessionLockSurface {
            id: surface
            color: "#" + NixInfo.palette.bg0

            // The playing album as a poster, like the wallpaper, with the password over it.
            FontLoader {
                id: hanken
                source: "file://" + NixInfo.font
            }
            Image {
                id: lockCover
                anchors.fill: parent
                source: root.now.cover ? "file://" + root.now.cover : ""
                sourceSize: Qt.size(240, 150)
                fillMode: Image.PreserveAspectCrop
                visible: false
            }
            MultiEffect {
                anchors.fill: parent
                source: lockCover
                visible: root.now.cover !== undefined && root.now.cover !== ""
                blurEnabled: true
                blurMax: 64
                blur: 1.0
                saturation: 0.1
            }
            Rectangle {
                anchors.fill: parent
                color: Qt.rgba(0x19 / 255, 0x17 / 255, 0x24 / 255, 0.62)
            }
            PlainText {
                id: lockTitle
                anchors.left: parent.left
                anchors.bottom: parent.bottom
                anchors.leftMargin: 64
                anchors.bottomMargin: 140
                width: parent.width - 520
                text: root.now.album || ""
                font.family: hanken.name
                font.weight: Font.Black
                font.pixelSize: 260
                font.letterSpacing: -10
                fontSizeMode: Text.HorizontalFit
                minimumPixelSize: 80
                color: "#" + NixInfo.palette.fg
            }
            PlainText {
                anchors.left: lockTitle.left
                anchors.leftMargin: 8
                anchors.top: lockTitle.bottom
                width: lockTitle.width
                text: [root.now.artist, root.now.year, root.now.track].filter(x => x).join("   ")
                font.family: hanken.name
                font.pixelSize: 22
                color: "#" + NixInfo.palette.grey
            }
            Image {
                anchors.right: parent.right
                anchors.bottom: parent.bottom
                anchors.margins: 96
                width: 300
                height: 300
                source: root.now.cover ? "file://" + root.now.cover : ""
                sourceSize: Qt.size(360, 360)
                fillMode: Image.PreserveAspectCrop
            }

            PlainText {
                anchors.right: parent.right
                anchors.rightMargin: 64
                y: 32
                text: clock.time
                color: "#" + NixInfo.palette.fg
                font.family: hanken.name
                font.pixelSize: 120
                font.weight: Font.Bold
            }
            Column {
                anchors.centerIn: parent
                spacing: 14
                // No frame: a fingerprint glyph at rest (a password field glyph when no reader), bars once typing.
                Item {
                    anchors.horizontalCenter: parent.horizontalCenter
                    width: 380
                    height: 64
                    PlainText {
                        id: glyph
                        anchors.centerIn: parent
                        visible: field.text === ""
                        text: root.fingerAvailable ? "\u{f0237}" : "\u{f07f5}"
                        color: root.status !== "" ? "#" + NixInfo.palette.red : root.accent
                        font.family: "Symbols Nerd Font"
                        font.pixelSize: 48
                        // A refused password: the glyph turns red and shakes, no text.
                        transform: Translate {
                            id: shakeX
                        }
                        Connections {
                            target: root
                            function onRefused() {
                                if (!root.calm)
                                    shake.restart();
                            }
                        }
                        SequentialAnimation {
                            id: shake
                            NumberAnimation { target: shakeX; property: "x"; to: -14; duration: 40 }
                            NumberAnimation { target: shakeX; property: "x"; to: 14; duration: 60 }
                            NumberAnimation { target: shakeX; property: "x"; to: -9; duration: 60 }
                            NumberAnimation { target: shakeX; property: "x"; to: 9; duration: 60 }
                            NumberAnimation { target: shakeX; property: "x"; to: 0; duration: 40 }
                        }
                    }
                    // One equaliser bar per typed character; heights follow a fixed pattern, not the input.
                    Row {
                        anchors.centerIn: parent
                        spacing: 5
                        Repeater {
                            model: field.length
                            Rectangle {
                                required property int index
                                anchors.verticalCenter: parent.verticalCenter
                                width: 6
                                radius: 2
                                color: "#" + NixInfo.palette.fg
                                height: 0
                                Component.onCompleted: height = [18, 30, 22, 38, 26, 34, 20, 28][index % 8]
                                Behavior on height {
                                    NumberAnimation {
                                        duration: root.calm ? 0 : 90
                                        easing.type: Easing.OutCubic
                                    }
                                }
                            }
                        }
                    }
                    Secret {
                        id: field
                        anchors.fill: parent
                        focus: true
                        enabled: !root.busy
                        color: "transparent"
                        font.pixelSize: 28
                        font.letterSpacing: 6
                        horizontalAlignment: TextInput.AlignHCenter
                        verticalAlignment: TextInput.AlignVCenter
                        cursorVisible: false
                        cursorDelegate: Item {}
                        onTextChanged: if (text !== "") root.status = ""
                        onAccepted: {
                            if (text === "")
                                return;
                            root.status = "";
                            root.busy = true;
                            password.pending = text;
                            text = "";
                            password.start();
                        }
                    }
                }
            }
            Component.onCompleted: field.forceActiveFocus()
        }
    }

    QtObject {
        id: clock
        property string time: Qt.formatTime(new Date(), "hh:mm")
    }
    Timer {
        running: lock.locked
        interval: 1000
        repeat: true
        onTriggered: clock.time = Qt.formatTime(new Date(), "hh:mm")
    }
}
