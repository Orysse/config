# Assuan replies of _pinentry.sh against a stub quickshell: escaping, cancel, curses fallback.
set -eu
script=$1
d=$(mktemp -d)
stub() { printf '#!%s\n%s\n' "$BASH" "$1" > "$d/quickshell"; chmod +x "$d/quickshell"; }
run() { PATH=$d:$PATH bash "$script" "$@"; }

stub 'case "$3:$4" in pin:ping) echo ok;; pin:ask) echo 1-42;; pin:result) printf "D:12%%3\n4";; esac'
out=$(printf 'SETDESC a%%0Ab\nGETPIN\nBYE\n' | run)
[ "$(sed -n 3p <<<"$out")" = "D 12%253%0A4" ] || { echo "bad data line: $out" >&2; exit 1; }

stub 'case "$3:$4" in pin:ping) echo ok;; pin:ask) echo 1-1;; pin:result) echo C;; esac'
out=$(printf 'GETPIN\nCONFIRM\n' | run)
[ "$(grep -c '^ERR 83886179' <<<"$out")" = 2 ] || { echo "cancel not reported: $out" >&2; exit 1; }

stub 'exit 1'
printf '#!%s\necho curses "$@"\n' "$BASH" > "$d/pinentry-curses"; chmod +x "$d/pinentry-curses"
[ "$(run --ttyname x </dev/null)" = "curses --ttyname x" ] || { echo "no curses fallback" >&2; exit 1; }
rm -rf "$d"
echo "pinentry passed"
