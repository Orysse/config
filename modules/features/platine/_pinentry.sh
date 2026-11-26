# pinentry for gpg-agent and age-plugin-yubikey: speaks Assuan on stdin/stdout and asks the
# Platine shell (Prompt.qml) through Quickshell IPC. The PIN comes back on the IPC reply's stdout
# and leaves only on our stdout: never in a command line, never on disk.
# Without a reachable shell (SSH, TTY, shell down) it hands over to pinentry-curses.
if ! [ "$(quickshell ipc call pin ping 2>/dev/null)" = ok ]; then
  exec pinentry-curses "$@"
fi

title="" desc="" label="" error=""

# Assuan percent-decoding of SETDESC & co, for display.
decode() {
  local s=${1//\\/\\\\}
  printf '%b' "${s//%/\\x}"
}
# Percent-encoding of the data line: %, CR and LF.
encode() {
  local s=${1//%/%25}
  s=${s//$'\r'/%0D}
  printf '%s' "${s//$'\n'/%0A}"
}

# Asks the shell and waits for the answer (5 min at most). Prints the reply.
ask() {
  local id reply i
  id=$(quickshell ipc call pin ask "$1" "$title" "$desc" "$label" "$error") || return 1
  [[ $id =~ ^[0-9]+-[0-9]+$ ]] || return 1
  for ((i = 0; i < 1500; i++)); do
    reply=$(quickshell ipc call pin result "$id") || reply=C
    if [ -n "$reply" ]; then
      printf '%s' "$reply"
      return 0
    fi
    sleep 0.2
  done
  quickshell ipc call pin cancel "$id" >/dev/null 2>&1 || true
  printf C
}

echo "OK Pleased to meet you"
while IFS= read -r line; do
  cmd=${line%% *}
  arg=""
  [ "$cmd" = "$line" ] || arg=${line#* }
  case ${cmd^^} in
    SETTITLE) title=$(decode "$arg"); echo OK ;;
    SETDESC) desc=$(decode "$arg"); echo OK ;;
    SETPROMPT) label=$(decode "$arg"); echo OK ;;
    SETERROR) error=$(decode "$arg"); echo OK ;;
    GETPIN)
      reply=$(ask pin) || reply=C
      error=""
      if [[ $reply == D:* ]]; then
        pin=${reply#D:}
        [ -z "$pin" ] || printf 'D %s\n' "$(encode "$pin")"
        pin="" reply=""
        echo OK
      else
        echo "ERR 83886179 Operation cancelled <Pinentry>"
      fi
      ;;
    CONFIRM)
      if [ "$arg" = "--one-button" ]; then
        ask message >/dev/null || true
        echo OK
      elif [ "$(ask confirm || echo C)" = OK ]; then
        echo OK
      else
        echo "ERR 83886179 Operation cancelled <Pinentry>"
      fi
      error=""
      ;;
    MESSAGE)
      ask message >/dev/null || true
      echo OK
      ;;
    GETINFO)
      case $arg in
        pid) echo "D $$"; echo OK ;;
        flavor) echo "D platine"; echo OK ;;
        version) echo "D 1.0"; echo OK ;;
        *) echo OK ;;
      esac
      ;;
    BYE) echo "OK closing connection"; exit 0 ;;
    # OPTION, SETKEYINFO, SETREPEAT*, SETQUALITYBAR*, SETTIMEOUT, RESET...: accepted, unused.
    *) echo OK ;;
  esac
done
