import QtQuick

// The only text input of the shell: lock password, polkit and pinentry answers; masked by default.
TextInput {
    echoMode: TextInput.Password
    passwordCharacter: "•"
    inputMethodHints: Qt.ImhSensitiveData | Qt.ImhNoPredictiveText
}
