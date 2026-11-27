# platine-nd: the player client's hands. The shell calls it with ids and indexes only; it asks
# Navidrome and drives mpv (platine-player) through its IPC socket. Stream URLs carry the Subsonic
# token: they are built here and go to mpv through stdin and the socket, never through a command
# line, and never back to the shell.
# The queue the shell reads is a mirror without URLs, queue.json, kept here in mpv's order: every
# change to mpv's playlist goes through this script.
dir=${XDG_RUNTIME_DIR:?}/platine
sock=$dir/mpv.sock
queue=$dir/queue.json

valid_id() { [[ $1 =~ ^[A-Za-z0-9_-]{1,64}$ ]]; }
valid_index() { [[ $1 =~ ^[0-9]{1,5}$ ]]; }

# One mpv IPC command, given as a JSON array on stdin; prints mpv's reply.
mpv_send() {
  jq -c '{command: .}' | socat -t 2 - UNIX-CONNECT:"$sock"
}
mpv_get() {
  jq -nc --arg p "$1" '["get_property", $p]' | mpv_send | jq -r '.data // empty'
}

# The mirror: a JSON array of {id, title, artist, album, duration}.
q_read() { if [ -s "$queue" ]; then cat "$queue"; else echo '[]'; fi; }
q_write() { jq -c . >"$queue.tmp" && mv "$queue.tmp" "$queue"; }
# Song entries from Subsonic song objects (untrusted text cleaned).
q_entries() {
  jq -c "$clean"' map({id, title: ((.title // "") | clean), artist: ((.artist // "") | clean),
    album: ((.album // "") | clean), duration: (.duration // 0)})'
}

# loadfile for one song: mode is "replace", "append", "append-play" or "insert-next".
load_song() {
  local id=$1 mode=$2 auth
  valid_id "$id" || return 1
  auth=$(subsonic_auth) || return 1
  printf '%s/rest/stream?id=%s&%s' "$nd" "$id" "$auth" |
    jq -Rc --arg mode "$mode" '["loadfile", ., $mode]' | mpv_send >/dev/null
}

# Subsonic song objects for these ids (one getSong each), as a JSON array.
songs_json() {
  local id
  for id in "$@"; do
    valid_id "$id" || continue
    subsonic getSong "id=$id" | jq -c '.["subsonic-response"].song // empty'
  done | jq -sc .
}

# Replace the queue with these songs (JSON array on stdin) and play, or add them at the end.
enqueue() {
  local mode=$1 songs first=1 id
  songs=$(cat)
  [ "$(jq length <<<"$songs")" -gt 0 ] || return 1
  while read -r id; do
    if [ "$mode" = replace ] && [ $first = 1 ]; then
      load_song "$id" replace
      first=0
    else
      load_song "$id" append-play
    fi
  done < <(jq -r '.[].id' <<<"$songs")
  if [ "$mode" = replace ]; then
    q_entries <<<"$songs" | q_write
  else
    jq -c --argjson add "$(q_entries <<<"$songs")" '. + $add' <(q_read) | q_write
  fi
}

cmd=${1:-}
shift || true
case $cmd in
  play) songs_json "$@" | enqueue replace ;;
  add) songs_json "$@" | enqueue add ;;
  album)
    valid_id "${1:-}" || exit 1
    subsonic getAlbum "id=$1" | jq -c '.["subsonic-response"].album.song // []' |
      enqueue "$([ "${2:-}" = add ] && echo add || echo replace)"
    # From a given song of the album (library: Enter on a song).
    if [ "${2:-}" = from ] && valid_index "${3:-}"; then
      jq -nc --argjson i "$3" '["playlist-play-index", $i]' | mpv_send >/dev/null
    fi
    ;;
  # Right after the current song.
  next)
    valid_id "${1:-}" || exit 1
    pos=$(mpv_get playlist-pos)
    valid_index "$pos" || { songs_json "$1" | enqueue add; exit; }
    load_song "$1" insert-next
    jq -c --argjson at "$((pos + 1))" --argjson add "$(songs_json "$1" | q_entries)" \
      '.[:$at] + $add + .[$at:]' <(q_read) | q_write
    ;;
  jump)
    valid_index "${1:-}" || exit 1
    jq -nc --argjson i "$1" '["playlist-play-index", $i]' | mpv_send >/dev/null
    ;;
  remove)
    valid_index "${1:-}" || exit 1
    jq -nc --argjson i "$1" '["playlist-remove", $i]' | mpv_send >/dev/null
    jq -c --argjson i "$1" 'del(.[$i])' <(q_read) | q_write
    ;;
  # Move entry i one step up or down (u or d).
  move)
    valid_index "${1:-}" || exit 1
    n=$(q_read | jq length)
    i=$1
    case ${2:-} in
      u) [ "$i" -gt 0 ] || exit 0; to=$((i - 1)); mpv_to=$to ;;
      d) [ "$i" -lt $((n - 1)) ] || exit 0; to=$((i + 1)); mpv_to=$((i + 2)) ;;
      *) exit 1 ;;
    esac
    # mpv's playlist-move puts the entry before index mpv_to.
    jq -nc --argjson a "$i" --argjson b "$mpv_to" '["playlist-move", $a, $b]' | mpv_send >/dev/null
    jq -c --argjson i "$i" --argjson j "$to" '.[$i] as $e | del(.[$i]) | .[:$j] + [$e] + .[$j:]' <(q_read) | q_write
    ;;
  # Library reads for the shell: cleaned JSON on stdout, no URL, no token.
  artists)
    # Cached an hour: a large collection's index is one big answer.
    cache=$dir/artists.json
    if [ ! -s "$cache" ] || [ -n "$(find "$cache" -mmin +60)" ]; then
      subsonic getArtists "" | jq -c "$clean"' [.["subsonic-response"].artists.index[]?.artist[]?
        | {id, name: ((.name // "") | clean), albums: (.albumCount // 0)}]' >"$cache.tmp" && mv "$cache.tmp" "$cache"
    fi
    cat "$cache"
    ;;
  artist)
    valid_id "${1:-}" || exit 1
    subsonic getArtist "id=$1" | jq -c "$clean"' [.["subsonic-response"].artist.album[]?
      | {id, name: ((.name // "") | clean), year: (.year // 0), songs: (.songCount // 0)}] | sort_by(.year)'
    ;;
  songs)
    valid_id "${1:-}" || exit 1
    subsonic getAlbum "id=$1" | jq -c "$clean"' [.["subsonic-response"].album.song[]?
      | {id, title: ((.title // "") | clean), artist: ((.artist // "") | clean), track: (.track // 0),
         disc: (.discNumber // 1), duration: (.duration // 0)}]'
    ;;
  # An album's cover at thumbnail size, cached; prints nothing, the shell reloads the image.
  thumb)
    valid_id "${1:-}" || exit 1
    out=$dir/thumbs/$1.img
    mkdir -p "$dir/thumbs"
    [ -s "$out" ] && exit 0
    if subsonic getCoverArt "id=$1&size=300" >"$out.tmp" && [ -s "$out.tmp" ]; then
      # Only images reach the shell (JPEG, PNG, RIFF/WebP by their first bytes).
      case $(head -c 4 "$out.tmp" | od -An -tx1 | tr -d ' \n') in
        ffd8ff* | 89504e47 | 52494646) mv "$out.tmp" "$out" ;;
        *) rm -f "$out.tmp"; exit 1 ;;
      esac
    else
      rm -f "$out.tmp"
      exit 1
    fi
    ;;
  thumb-echo)
    "$0" thumb "${1:-}" && echo "$1"
    ;;
  # Thumbnails for these album ids (or every album of the library with "all"), six at a time;
  # each id is printed once its file is there, so the shell shows it at once.
  thumbs)
    mkdir -p "$dir/thumbs"
    if [ "${1:-}" = all ]; then
      [ -s "$dir/albums.json" ] || exit 0
      mapfile -t ids < <(jq -r '.[].id' "$dir/albums.json")
    else
      ids=("$@")
    fi
    # Cached ones are printed now; the others go to six parallel downloads, printed when done.
    for id in "${ids[@]}"; do
      valid_id "$id" || continue
      if [ -s "$dir/thumbs/$id.img" ]; then echo "$id"; else printf '%s\0' "$id" >&3; fi
    done 3> >(xargs -0 -r -P 6 -n 1 "$0" thumb-echo)
    # The downloads run in the process substitution: wait for them before exiting.
    wait "$!"
    ;;
  # Album lists for the player's home: recent (played), newest (added), frequent, random, starred.
  albums)
    case ${1:-} in
      recent | newest | frequent | random) type=$1 ;;
      starred) type=starred ;;
      *) exit 1 ;;
    esac
    size=24
    if [ "$type" = starred ]; then
      subsonic getStarred2 "" | jq -c '.["subsonic-response"].starred2.album // []'
    else
      subsonic getAlbumList2 "type=$type&size=$size" | jq -c '.["subsonic-response"].albumList2.album // []'
    fi | jq -c "$clean"' .[0:'"$size"'] | map({id, name: ((.name // "") | clean),
      artist: ((.artist // "") | clean), artistId: (.artistId // ""), year: (.year // 0)})'
    ;;
  star | unstar)
    valid_id "${1:-}" || exit 1
    subsonic "$cmd" "id=$1" >/dev/null
    ;;
  *)
    echo "usage: platine-nd play|add <song id>… | album <album id> [add|from <index>] | next <song id> | jump|remove <index> | move <index> u|d | artists | artist <id> | songs <album id> | thumb <album id> | star|unstar <id>" >&2
    exit 2
    ;;
esac
