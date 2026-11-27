# Follows the player (mpv, or Feishin until it goes) and publishes the playing album to
# $XDG_RUNTIME_DIR/platine, straight from
# Navidrome: the song by its id (mpv: the stream URL; Feishin: mpris:trackid), its cover, lyrics
# and file details,
# and the album list for the launcher.
# Never decodes images and never reads the MPRIS cover URL (it carries the Subsonic token).
dir=${XDG_RUNTIME_DIR:?}/platine
covers=$dir/covers
albums=$dir/albums.json
mkdir -p "$covers"

# Album list for the launcher (Super+M), at most hourly: pages of 500.
refresh_albums() {
  local offset=0 page n parts=$albums.parts
  if [ -s "$albums" ] && [ -z "$(find "$albums" -mmin +60)" ]; then
    return 0
  fi
  # Pages go through a file: a 500-album page is larger than one command-line argument may be.
  : >"$parts"
  while :; do
    page=$(subsonic getAlbumList2 "type=alphabeticalByArtist&size=500&offset=$offset") || {
      echo "platine: album list unreachable" >&2
      rm -f "$parts"
      return 0
    }
    jq -c '.["subsonic-response"].albumList2.album // []' <<<"$page" >>"$parts"
    n=$(jq '.["subsonic-response"].albumList2.album // [] | length' <<<"$page")
    [ "$n" -eq 500 ] && [ "$offset" -lt 20000 ] || break
    offset=$((offset + 500))
  done
  jq -sc "$clean"' add | map({id, name: (.name | clean), artist: ((.artist // "") | clean), year})' \
    "$parts" >"$albums.tmp" && mv "$albums.tmp" "$albums"
  rm -f "$parts"
}

# Lyrics and file details of the playing track, for the music mode.
details() {
  local song=$1 sid=$2 lyr
  lyr=$(subsonic getLyricsBySongId "id=$sid") || lyr='{}'
  jq -n --argjson s "$song" --argjson l "$lyr" "$clean"'
    (($l["subsonic-response"].lyricsList.structuredLyrics) // []) as $all
    | ((($all | map(select(.synced)) | first) // ($all | first)) // {}) as $ly
    | {track_no: $s.track, disc: $s.discNumber, suffix: (($s.suffix // "") | clean), rate: $s.samplingRate,
       bits: $s.bitDepth, synced: ($ly.synced // false),
       lines: ((($ly.line // [])[0:400]) | map({t: ((.start // 0) / 1000), text: ((.value // "") | .[0:200] | clean)}))}
  ' >"$dir/lyrics.json.tmp" && mv "$dir/lyrics.json.tmp" "$dir/lyrics.json"
}

# The player: the one playing, else platine-player (mpv), else Feishin until it goes.
player() {
  local p
  for p in mpv Feishin; do
    [ "$(playerctl --player=$p status 2>/dev/null)" = Playing ] && { echo $p; return; }
  done
  playerctl --player=mpv status >/dev/null 2>&1 && echo mpv || echo Feishin
}
players=mpv
meta() { playerctl --player="$players" metadata "$1" 2>/dev/null || true; }

# A cover file is an image or nothing: JPEG, PNG or WebP by their first bytes.
is_image() {
  case $(head -c 12 "$1" | od -An -tx1 | tr -d ' \n') in
    ffd8ff* | 89504e47* | 52494646????????57454250) return 0 ;;
    *) return 1 ;;
  esac
}

# Scrobbling for mpv (Feishin scrobbles itself), as Last.fm counts it: "now playing" at the start,
# the listen once half the track or 4 minutes have played; tracks under 30 s are not counted.
# mpv's position is the time listened, pauses excluded. A new track cancels the pending listen.
scrobble_pid=""
scrobble() {
  local sid=$1 duration=$2 need pos
  [ -n "$scrobble_pid" ] && kill "$scrobble_pid" 2>/dev/null
  scrobble_pid=""
  [ "$players" = mpv ] || return 0
  (
    subsonic scrobble "id=$sid&submission=false" >/dev/null || true
    [ "$duration" -ge 30 ] || exit 0
    need=$((duration / 2 < 240 ? duration / 2 : 240))
    while sleep 5; do
      pos=$(playerctl --player=mpv position 2>/dev/null) || continue
      if [ "${pos%.*}" -ge "$need" ]; then
        subsonic scrobble "id=$sid&submission=true&time=$(date +%s)000" >/dev/null ||
          echo "platine: scrobble failed" >&2
        exit 0
      fi
    done
  ) </dev/null &
  scrobble_pid=$!
}

last_sid="" song="" path="" details_sid=""
handle() {
  local tid sid status album_id cover_id url
  players=$(player)
  tid=$(meta mpris:trackid)
  tid=${tid//\'/}
  sid=${tid##*/}
  # mpv plays Navidrome stream URLs: the song id is their id parameter. Only the id is kept; the
  # URL also carries the token and is neither logged nor written anywhere.
  url=$(meta xesam:url)
  if [[ $url == "$nd"/rest/stream\?* ]]; then
    sid=${url#*[?&]id=}
    sid=${sid%%&*}
  fi
  url=""
  status=$(playerctl --player="$players" status 2>/dev/null || true)
  [[ $sid =~ ^[A-Za-z0-9_-]{1,64}$ ]] || return 0
  if [ "$sid" != "$last_sid" ]; then
    song=$(subsonic getSong "id=$sid") || {
      echo "platine: navidrome unreachable" >&2
      return 0
    }
    song=$(jq -c '.["subsonic-response"].song // empty' <<<"$song")
    [ -n "$song" ] || return 0
    last_sid=$sid
    scrobble "$sid" "$(jq -r '.duration // 0 | floor' <<<"$song")"
    rm -f "$dir/lyrics.json"
    album_id=$(jq -r '.albumId // ""' <<<"$song")
    # The album's cover, not the song's: songs with embedded art each have their own coverArt
    # id, and the wallpaper would redo its transition (and reload) on every track of an album.
    # Navidrome serves an album's cover from its id; the song's own is the fallback.
    cover_id=$album_id
    [ -n "$cover_id" ] || cover_id=$(jq -r '.coverArt // ""' <<<"$song")
    [[ $album_id =~ ^[A-Za-z0-9_-]{1,64}$ ]] || album_id=""
    [[ $cover_id =~ ^[A-Za-z0-9_-]{1,96}$ ]] || cover_id=""
    path=""
    if [ -n "$cover_id" ]; then
      # 1200 px: the lock, greeter and feuille show it large.
      path=$covers/$cover_id.img
      if [ ! -s "$path" ]; then
        if subsonic getCoverArt "id=$cover_id&size=1200" >"$path.tmp" && is_image "$path.tmp"; then
          mv "$path.tmp" "$path"
        else
          rm -f "$path.tmp"
          echo "platine: cover unreachable" >&2
          path=""
        fi
      fi
    fi
    # Keep the 20 most recent covers: they weigh up to ~2 MB and this is RAM (tmpfs).
    find "$covers" -name '*.img' -printf '%T@ %p\n' | sort -rn | tail -n +21 | cut -d' ' -f2- | xargs -r rm -f
  fi
  jq -n --argjson s "$song" --arg status "$status" --arg cover "$path" "$clean"'
    {song_id: ($s.id // ""), album_id: ($s.albumId // ""), cover: $cover, album: (($s.album // "") | clean),
     artist: (($s.displayAlbumArtist // $s.albumArtist // $s.artist // "") | clean),
     year: $s.year, track: (($s.title // "") | clean), status: ($status | clean)}
  ' >"$dir/now.json.tmp" && mv "$dir/now.json.tmp" "$dir/now.json"
  # Lyrics after now.json: the wallpaper and the fil must not wait for them.
  [ "$sid" != "$details_sid" ] && details_sid=$sid && details "$song" "$sid"
  refresh_albums
  # The greeter (another user) shows the last album: album fields only, never the track.
  greeter=/var/lib/platine-greeter
  if [ -w "$greeter" ]; then
    jq '{album, artist, year}' "$dir/now.json" >"$greeter/last.json.tmp" && mv "$greeter/last.json.tmp" "$greeter/last.json"
    if [ -n "$path" ]; then
      cp -- "$path" "$greeter/cover.jpg.tmp" && mv "$greeter/cover.jpg.tmp" "$greeter/cover.jpg"
    else
      rm -f "$greeter/cover.jpg"
    fi
  fi
}

# Default wall at login: the album the greeter showed, until something plays (handle overwrites it).
greeter=/var/lib/platine-greeter
if [ ! -e "$dir/now.json" ] && [ -s "$greeter/last.json" ] && [ -s "$greeter/cover.jpg" ]; then
  jq -c --arg cover "$greeter/cover.jpg" '{album_id: "", cover: $cover, album, artist, year, track: "", status: ""}' \
    "$greeter/last.json" >"$dir/now.json.tmp" && mv "$dir/now.json.tmp" "$dir/now.json"
fi

refresh_albums
handle
# Debounce: a burst of track changes (fast "next") yields a single handle.
# Both players' events; handle picks the one to follow each time.
playerctl --all-players --follow metadata --format '{{mpris:trackid}} {{status}}' |
  while read -r _; do
    while read -r -t 0.25 _; do :; done
    # One bad track must not end the loop (errexit is off inside a function called with ||).
    handle || echo "platine: track skipped" >&2
  done
