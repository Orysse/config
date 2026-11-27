import Quickshell
import Quickshell.Io
import Quickshell.Wayland
import Quickshell.Services.Polkit
import QtQuick
import NixInfo

// Authentication prompts, drawn like the lock: the polkit agent (replacing polkit-gnome) and the
// YubiKey PIN / confirmation asked by gpg-agent and age-plugin-yubikey through platine-pinentry.
// Full screen with the keyboard taken, so the prompt cannot be mistaken for a window.
// Secrets go back to polkit (submit) or to the pinentry through the IPC reply, nowhere else.
PanelWindow {
    id: prompt
    required property string accent
    property bool calm: false

    readonly property color fg: "#" + NixInfo.palette.fg
    readonly property color red: "#" + NixInfo.palette.red
    readonly property color dim: Qt.rgba(0xe0 / 255, 0xde / 255, 0xf4 / 255, 0.55)
    readonly property string sans: "Hanken Grotesk"
    readonly property string mono: "IBM Plex Mono"
    readonly property real u: height / 1200

    PolkitAgent {
        id: agent
    }
    readonly property var flow: agent.isActive ? agent.flow : null

    // Pinentry requests: one shown, the others wait. Replies wait in `replies` until fetched.
    property var pin: null
    property var queue: []
    property var replies: ({})
    property int serial: 0
    function nextPin() {
        pin = queue.length > 0 ? queue[0] : null;
        queue = queue.slice(1);
    }
    function answer(reply) {
        if (!pin)
            return;
        const r = Object.assign({}, replies);
        r[pin.id] = reply;
        replies = r;
        field.text = "";
        nextPin();
    }
    IpcHandler {
        target: "pin"
        function ping(): string {
            return "ok";
        }
        // kind: "pin", "confirm" or "message". Returns the id to poll with result().
        function ask(kind: string, title: string, desc: string, label: string, error: string): string {
            prompt.serial++;
            const req = {
                id: prompt.serial + "-" + Date.now(),
                kind: ["pin", "confirm", "message"].indexOf(kind) >= 0 ? kind : "message",
                title: title.slice(0, 80),
                desc: desc.slice(0, 600),
                label: label.slice(0, 80),
                error: error.slice(0, 200)
            };
            if (prompt.pin)
                prompt.queue = prompt.queue.concat([req]);
            else
                prompt.pin = req;
            return req.id;
        }
        // "" while pending, then "D:<pin>", "OK" or "C" once; unknown ids read as cancelled.
        function result(id: string): string {
            if (prompt.pin && prompt.pin.id === id)
                return "";
            if (prompt.queue.some(q => q.id === id))
                return "";
            const r = prompt.replies[id];
            const rest = Object.assign({}, prompt.replies);
            delete rest[id];
            prompt.replies = rest;
            return r === undefined ? "C" : r;
        }
        function cancel(id: string): void {
            if (prompt.pin && prompt.pin.id === id)
                prompt.answer("C");
            prompt.queue = prompt.queue.filter(q => q.id !== id);
        }
    }

    // What is on screen: polkit first, then the pinentry queue.
    readonly property string kind: flow ? "polkit" : pin ? pin.kind : ""
    readonly property bool shown: kind !== ""
    readonly property bool needsInput: flow ? flow.isResponseRequired : kind === "pin"
    onNeedsInputChanged: if (needsInput) field.forceActiveFocus()
    onShownChanged: {
        field.text = "";
        if (shown && !calm)
            settle.restart();
        if (shown)
            needsInput ? field.forceActiveFocus() : keys.forceActiveFocus();
    }

    function submit() {
        if (flow) {
            if (flow.isResponseRequired)
                flow.submit(field.text);
            field.text = "";
        } else if (pin) {
            answer(pin.kind === "pin" ? "D:" + field.text : "OK");
        }
    }
    function cancel() {
        field.text = "";
        if (flow)
            flow.cancelAuthenticationRequest();
        else if (pin)
            answer("C");
    }

    WlrLayershell.layer: WlrLayer.Overlay
    WlrLayershell.namespace: "platine-prompt"
    WlrLayershell.keyboardFocus: shown ? WlrKeyboardFocus.Exclusive : WlrKeyboardFocus.None
    exclusionMode: ExclusionMode.Ignore
    anchors {
        top: true
        bottom: true
        left: true
        right: true
    }
    color: "transparent"
    visible: shown

    Item {
        id: stage
        anchors.fill: parent
        // No musical gesture here: there at once, with a slight settle, recognisable among all.
        NumberAnimation on scale {
            id: settle
            running: false
            from: 1.012
            to: 1
            duration: 120
            easing.type: Easing.OutCubic
        }
        Item {
            id: keys
            Keys.onPressed: event => {
                if (event.key === Qt.Key_Escape)
                    prompt.cancel();
                else if (event.key === Qt.Key_Return || event.key === Qt.Key_Enter)
                    prompt.submit();
                else
                    return;
                event.accepted = true;
            }
        }

        Rectangle {
            anchors.fill: parent
            color: Qt.rgba(0x19 / 255, 0x17 / 255, 0x24 / 255, 0.94)
        }
        Image {
            anchors.fill: parent
            source: "file://" + NixInfo.grain
            fillMode: Image.Tile
            opacity: 0.07
        }

        Column {
            x: 110 * prompt.u
            anchors.verticalCenter: parent.verticalCenter
            width: Math.min(parent.width - 220 * prompt.u, 1100 * prompt.u)
            spacing: 18 * prompt.u

            // A piece of fil in the accent, red once an attempt failed.
            Rectangle {
                width: 120 * prompt.u
                height: 6 * prompt.u
                color: prompt.flow && prompt.flow.supplementaryIsError || prompt.pin && prompt.pin.error ? prompt.red : prompt.accent
            }
            PlainText {
                text: prompt.flow ? "autorisation" : prompt.pin && prompt.pin.title ? prompt.pin.title : "yubikey"
                color: prompt.dim
                font.family: prompt.sans
                font.weight: Font.Bold
                font.pixelSize: 16 * prompt.u
                font.letterSpacing: 3.5 * prompt.u
                font.capitalization: Font.AllUppercase
            }
            PlainText {
                width: parent.width
                text: prompt.flow ? prompt.flow.message : prompt.pin ? prompt.pin.desc : ""
                wrapMode: Text.Wrap
                maximumLineCount: 6
                elide: Text.ElideRight
                color: prompt.fg
                font.family: prompt.sans
                font.weight: Font.Bold
                font.pixelSize: 34 * prompt.u
            }
            PlainText {
                visible: !!prompt.flow
                text: prompt.flow ? prompt.flow.actionId : ""
                color: prompt.dim
                font.family: prompt.mono
                font.pixelSize: 15 * prompt.u
            }
            Item {
                width: 1
                height: 24 * prompt.u
            }
            PlainText {
                visible: prompt.needsInput
                text: (prompt.flow ? prompt.flow.inputPrompt : prompt.pin ? prompt.pin.label : "").replace(/:\s*$/, "") || "code"
                color: prompt.dim
                font.family: prompt.sans
                font.weight: Font.Bold
                font.pixelSize: 14 * prompt.u
                font.letterSpacing: 3 * prompt.u
                font.capitalization: Font.AllUppercase
            }
            Secret {
                id: field
                visible: prompt.needsInput
                width: parent.width
                echoMode: prompt.flow && prompt.flow.responseVisible ? TextInput.Normal : TextInput.Password
                color: prompt.fg
                font.family: prompt.sans
                font.weight: Font.Black
                font.pixelSize: 56 * prompt.u
                cursorDelegate: Rectangle {
                    width: 6 * prompt.u
                    color: prompt.accent
                }
                Keys.onPressed: event => {
                    if (event.key === Qt.Key_Escape)
                        prompt.cancel();
                    else if (event.key === Qt.Key_Return || event.key === Qt.Key_Enter)
                        prompt.submit();
                    else
                        return;
                    event.accepted = true;
                }
            }
            PlainText {
                width: parent.width
                visible: text !== ""
                text: prompt.flow ? prompt.flow.supplementaryMessage : prompt.pin ? prompt.pin.error : ""
                wrapMode: Text.Wrap
                color: prompt.flow && !prompt.flow.supplementaryIsError ? prompt.dim : prompt.red
                font.family: prompt.sans
                font.weight: Font.Bold
                font.pixelSize: 18 * prompt.u
            }
            PlainText {
                text: prompt.kind === "message" ? "entrée  fermer" : "entrée  valider  ·  échap  annuler"
                color: Qt.rgba(0xe0 / 255, 0xde / 255, 0xf4 / 255, 0.35)
                font.family: prompt.mono
                font.pixelSize: 14 * prompt.u
            }
        }
    }
}
