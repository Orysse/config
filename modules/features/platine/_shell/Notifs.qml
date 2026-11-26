import Quickshell
import Quickshell.Io
import Quickshell.Wayland
import Quickshell.Services.Notifications
import QtQuick
import NixInfo

// Notification server, replacing mako. Text only: no images, markup, links or actions.
PanelWindow {
    id: notifs
    readonly property color fg: "#" + NixInfo.palette.fg
    readonly property color grey: "#" + NixInfo.palette.grey
    property var history: []

    WlrLayershell.layer: WlrLayer.Overlay
    WlrLayershell.namespace: "platine-notifs"
    WlrLayershell.keyboardFocus: WlrKeyboardFocus.None
    exclusionMode: ExclusionMode.Ignore
    anchors {
        top: true
        right: true
    }
    margins.top: 16
    margins.right: 8
    implicitWidth: 400
    implicitHeight: Math.max(1, stack.implicitHeight)
    color: "transparent"
    visible: cards.count > 0

    NotificationServer {
        keepOnReload: false
        bodySupported: true
        bodyMarkupSupported: false
        bodyHyperlinksSupported: false
        bodyImagesSupported: false
        imageSupported: false
        actionsSupported: false
        onNotification: n => {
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

    Column {
        id: stack
        width: parent.width
        spacing: 8
        Repeater {
            model: cards
            Rectangle {
                id: card
                required property int index
                required property string summary
                required property string body
                required property string app
                required property bool critical
                width: stack.width
                implicitHeight: text.implicitHeight + 28
                radius: 12
                color: Qt.rgba(0x19 / 255, 0x17 / 255, 0x24 / 255, 0.94)
                border.width: critical ? 1 : 0
                border.color: "#" + NixInfo.palette.red
                Column {
                    id: text
                    x: 16
                    y: 14
                    width: parent.width - 32
                    spacing: 2
                    PlainText {
                        width: parent.width
                        text: card.summary
                        color: notifs.fg
                        font.weight: Font.DemiBold
                        font.pixelSize: 15
                    }
                    PlainText {
                        width: parent.width
                        visible: card.body !== ""
                        text: card.body
                        color: notifs.grey
                        font.pixelSize: 14
                        wrapMode: Text.Wrap
                        maximumLineCount: 4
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
}
