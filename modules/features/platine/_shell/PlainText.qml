import QtQuick

// The only text component of the shell: tag text is never parsed as rich text.
Text {
    textFormat: Text.PlainText
    elide: Text.ElideRight
}
