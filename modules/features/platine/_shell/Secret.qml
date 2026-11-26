import QtQuick

// The only text input of the shell: the lock screen password, never echoed.
TextInput {
    echoMode: TextInput.Password
    passwordCharacter: "•"
    inputMethodHints: Qt.ImhSensitiveData | Qt.ImhNoPredictiveText
}
