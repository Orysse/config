import QtQuick

// The player's pages, at the top right of each: accueil · bibliothèque · écoute. The current one
// in full white; Tab / Shift+Tab or 1 2 3 move between them (each page handles its keys).
Row {
    id: nav
    property string current: "home"
    property real u: 1
    spacing: 30 * u
    Repeater {
        model: [["home", "accueil", "1"], ["library", "bibliothèque", "2"], ["playing", "écoute", "3"]]
        PlainText {
            required property var modelData
            text: modelData[2] + "  " + modelData[1]
            color: Qt.rgba(0xe0 / 255, 0xde / 255, 0xf4 / 255, modelData[0] === nav.current ? 0.95 : 0.35)
            font.family: "Hanken Grotesk"
            font.weight: Font.Bold
            font.pixelSize: 14 * nav.u
            font.letterSpacing: 3 * nav.u
            font.capitalization: Font.AllUppercase
        }
    }
}
