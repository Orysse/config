import Quickshell
import Quickshell.Io
import Quickshell.Wayland
import Quickshell.Services.Notifications
import QtQuick
import QtQuick.Effects
import NixInfo
import "Curves.js" as Curves

// Notification server, replacing mako. Text only: no images, markup, links or actions.
// Cards hang from the fil at the top right: a piece of fil as their top edge (it glints as the
// card drops), the album cover under grain, contrast and darkening as their body.
PanelWindow {
    id: notifs
    required property var now
    required property string accent
    property bool calm: false
    readonly property color fg: "#" + NixInfo.palette.fg
    readonly property color grey: "#" + NixInfo.palette.grey
    readonly property string sans: "Hanken Grotesk"
    readonly property string serif: "IBM Plex Serif"
    readonly property string cover: now.cover ? "file://" + now.cover : ""
    property var history: []

    WlrLayershell.layer: WlrLayer.Overlay
    WlrLayershell.namespace: "platine-notifs"
    WlrLayershell.keyboardFocus: WlrKeyboardFocus.None
    exclusionMode: ExclusionMode.Ignore
    anchors {
        top: true
        right: true
    }
    // Just under the fil (columns band and track line take the top 8 px).
    margins.top: 12
    margins.right: 16
    implicitWidth: 420
    implicitHeight: Math.max(1, list.contentHeight)
    color: "transparent"
    visible: cards.count > 0 || list.removing

    NotificationServer {
        keepOnReload: false
        bodySupported: true
        bodyMarkupSupported: false
        bodyHyperlinksSupported: false
        bodyImagesSupported: false
        imageSupported: false
        actionsSupported: false
        onNotification: n => {
            // niri's own screenshot notice: the capture card (Capture.qml) stands in for it.
            if (n.appName === "niri" && n.summary === "Screenshot captured") {
                n.dismiss();
                return;
            }
            cards.insert(0, {
                summary: n.summary,
                body: n.body,
                app: n.appName,
                critical: n.urgency === NotificationUrgency.Critical
            });
            while (cards.count > 3)
                notifs.close(cards.count - 1);
            n.dismiss();
        }
    }
    ListModel {
        id: cards
    }

    function close(i) {
        notifs.history = [cards.get(i)].map(c => ({ summary: c.summary, body: c.body, app: c.app, critical: c.critical }))
            .concat(notifs.history).slice(0, 20);
        cards.remove(i);
    }

    IpcHandler {
        target: "notifs"
        function dismiss(): void {
            if (cards.count > 0)
                notifs.close(0);
        }
        function restore(): void {
            if (notifs.history.length > 0) {
                cards.insert(0, notifs.history[0]);
                notifs.history = notifs.history.slice(1);
            }
        }
    }

    ListView {
        id: list
        property bool removing: false
        width: parent.width
        height: contentHeight
        interactive: false
        spacing: 12
        model: cards
        // Cards unroll from the fil (see the delegate); they go back up into it.
        remove: Transition {
            SequentialAnimation {
                PropertyAction { target: list; property: "removing"; value: true }
                NumberAnimation { property: "y"; to: -200; duration: notifs.calm ? 0 : Curves.leaveMs; easing.type: Easing.Bezier; easing.bezierCurve: Curves.springCurve }
                PropertyAction { target: list; property: "removing"; value: false }
            }
        }
        displaced: Transition {
            NumberAnimation { property: "y"; duration: notifs.calm ? 0 : Curves.rowMs; easing.type: Easing.Bezier; easing.bezierCurve: Curves.springCurve }
        }

        delegate: Item {
            id: card
            required property int index
            required property string summary
            required property string body
            required property string app
            required property bool critical
            width: list.width
            // Unrolls from the fil like a blind: the bottom edge drops, the text stays put.
            property real unroll: notifs.calm ? 1 : 0
            NumberAnimation on unroll {
                running: !notifs.calm
                from: 0
                to: 1
                duration: Curves.cardMs
                easing.type: Easing.Bezier
                easing.bezierCurve: Curves.springCurve
            }
            height: (text.implicitHeight + 46) * unroll
            clip: true
            readonly property color edgeColor: critical ? "#" + NixInfo.palette.red : index === 0 ? notifs.accent : Qt.rgba(1, 1, 1, 0.18)

            // Body: the cover, darkened and contrasted, then grain.
            Rectangle {
                anchors.fill: parent
                color: "#" + NixInfo.palette.bg1
            }
            Image {
                id: art
                anchors.fill: parent
                source: notifs.cover
                sourceSize: Qt.size(420, 420)
                fillMode: Image.PreserveAspectCrop
                visible: false
            }
            MultiEffect {
                anchors.fill: parent
                source: art
                visible: art.status === Image.Ready
                blurEnabled: true
                blurMax: 32
                blur: 0.5
                saturation: 0.2
                contrast: 0.35
                brightness: -0.42
            }
            Rectangle {
                anchors.fill: parent
                color: Qt.rgba(0x19 / 255, 0x17 / 255, 0x24 / 255, 0.30)
            }
            Image {
                anchors.fill: parent
                source: "file://" + NixInfo.grain
                fillMode: Image.Tile
                opacity: 0.12
            }

            // The piece of fil on top, with a glint as the card lands.
            Rectangle {
                width: parent.width
                height: 4
                color: card.edgeColor
                Rectangle {
                    id: shine
                    property real at: 1
                    visible: at < 1
                    x: -width + (parent.width + width) * at
                    width: 160
                    height: 4
                    gradient: Gradient {
                        orientation: Gradient.Horizontal
                        GradientStop { position: 0; color: "transparent" }
                        GradientStop { position: 0.5; color: "white" }
                        GradientStop { position: 1; color: "transparent" }
                    }
                    SequentialAnimation on at {
                        running: !notifs.calm
                        PauseAnimation { duration: 200 }
                        NumberAnimation { from: 0; to: 1; duration: 520; easing.type: Easing.OutQuad }
                    }
                }
            }

            Column {
                id: text
                x: 20
                y: 22
                width: parent.width - 40
                spacing: 4
                PlainText {
                    width: parent.width
                    visible: card.app !== ""
                    text: card.app
                    elide: Text.ElideRight
                    color: card.critical ? "#" + NixInfo.palette.red : Qt.rgba(1, 1, 1, 0.5)
                    font.family: notifs.sans
                    font.weight: Font.Bold
                    font.pixelSize: 11
                    font.letterSpacing: 2.2
                    font.capitalization: Font.AllUppercase
                }
                PlainText {
                    width: parent.width
                    text: card.summary
                    color: notifs.fg
                    font.family: notifs.sans
                    font.weight: Font.Bold
                    font.pixelSize: 17
                    wrapMode: Text.Wrap
                    maximumLineCount: 2
                    elide: Text.ElideRight
                }
                PlainText {
                    width: parent.width
                    visible: card.body !== ""
                    text: card.body
                    color: Qt.rgba(0xe0 / 255, 0xde / 255, 0xf4 / 255, 0.72)
                    font.family: notifs.serif
                    font.italic: true
                    font.pixelSize: 15
                    wrapMode: Text.Wrap
                    maximumLineCount: 4
                    elide: Text.ElideRight
                }
            }
            // Critical ones stay; the rest leave after 6 s.
            Timer {
                running: !card.critical
                interval: 6000
                onTriggered: notifs.close(card.index)
            }
        }
    }
}
