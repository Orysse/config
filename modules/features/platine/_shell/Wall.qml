import Quickshell
import Quickshell.Wayland
import QtQuick
import NixInfo

// Wallpaper layer. Flat base colour until the album poster arrives (G14).
PanelWindow {
    required property var modelData
    screen: modelData

    WlrLayershell.layer: WlrLayer.Background
    WlrLayershell.namespace: "platine-wall"
    exclusionMode: ExclusionMode.Ignore
    anchors {
        top: true
        bottom: true
        left: true
        right: true
    }
    color: "#" + NixInfo.palette.bg0
}
