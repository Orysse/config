# Follows Feishin and publishes the playing album to $XDG_RUNTIME_DIR/platine.
# Never decodes images and never reads the MPRIS cover URL (it carries the Subsonic token).
dir=${XDG_RUNTIME_DIR:?}/platine
covers=$dir/covers
albums=$dir/albums.json
albums_url=https://wall.int.abe.lc/wall/albums.json
mkdir -p "$covers"

refresh_albums() {
  if [ -s "$albums" ] && [ -z "$(find "$albums" -mmin +60)" ] && [ "${1:-}" != force ]; then
    return 0
  fi
  if curl --fail -sS --proto '=https' --max-redirs 0 --max-time 10 --max-filesize 5000000 \
    -o "$albums.tmp" -- "$albums_url"; then
    mv "$albums.tmp" "$albums"
  else
    echo "platine: albums.json unreachable" >&2
  fi
}


# Navidrome (Subsonic API) with the owner's account; the password stays in the sops file and in
# this process: the per-request token goes to curl through stdin, never through argv.
nd=https://navidrome.abe.lc
nd_user=abelc
pass_file=${NAVIDROME_PASSWORD_FILE:-/run/secrets/api/navidrome}
subsonic() {
  local method=$1 query=$2 salt token
  [ -r "$pass_file" ] || return 1
  salt=$(head -c 12 /dev/urandom | od -An -tx1 | tr -d ' \n')
  token=$(printf '%s%s' "$(<"$pass_file")" "$salt" | md5sum | cut -d' ' -f1)
  printf 'url = "%s/rest/%s?u=%s&t=%s&s=%s&v=1.16.1&c=platine&f=json&%s"\n' \
    "$nd" "$method" "$nd_user" "$token" "$salt" "$query" |
    curl --fail -sS --proto '=https' --max-redirs 0 --max-time 10 --max-filesize 3000000 -K -
}

# Lyrics and file details of the playing track, for the music mode. Once per track.
last_key=""
details() {
  local artist=$1 album=$2 track=$3 key q res song sid lyr
  key="$artist|$album|$track"
  [ "$key" != "$last_key" ] || return 0
  last_key=$key
  rm -f "$dir/lyrics.json"
  [ -n "$track" ] || return 0
  q=$(jq -rn --arg q "$track" '$q | @uri')
  res=$(subsonic search3 "query=$q&songCount=20&albumCount=0&artistCount=0") || {
    echo "platine: navidrome unreachable" >&2
    return 0
  }
  song=$(jq -c --arg t "$track" --arg a "$album" '
    (.["subsonic-response"].searchResult3.song // []) as $s
    | ($s | map(select(.title == $t and .album == $a))) + ($s | map(select(.title == $t))) | first // empty
  ' <<<"$res")
  [ -n "$song" ] || return 0
  sid=$(jq -r '.id' <<<"$song")
  [[ $sid =~ ^[A-Za-z0-9_-]{1,64}$ ]] || return 0
  lyr=$(subsonic getLyricsBySongId "id=$sid") || lyr='{}'
  # Untrusted text again: same cleaning, lines capped.
  jq -n --argjson s "$song" --argjson l "$lyr" '
    def clean: gsub("[\u0000-\u001f\u007f‪-‮⁦-⁩]"; "") | .[0:200];
    (($l["subsonic-response"].lyricsList.structuredLyrics) // []) as $all
    | ((($all | map(select(.synced)) | first) // ($all | first)) // {}) as $ly
    | {track_no: $s.track, disc: $s.discNumber, suffix: (($s.suffix // "") | clean), rate: $s.samplingRate,
       bits: $s.bitDepth, synced: ($ly.synced // false),
       lines: ((($ly.line // [])[0:400]) | map({t: ((.start // 0) / 1000), text: ((.value // "") | clean)}))}
  ' >"$dir/lyrics.json.tmp" && mv "$dir/lyrics.json.tmp" "$dir/lyrics.json"
}
meta() { playerctl --player=Feishin metadata "$1" 2>/dev/null || true; }

handle() {
  local album artist track status match id cover path
  album=$(meta xesam:album)
  artist=$(meta xesam:albumArtist)
  track=$(meta xesam:title)
  status=$(playerctl --player=Feishin status 2>/dev/null || true)
  [ -n "$album" ] || return 0
  refresh_albums
  [ -s "$albums" ] || return 0
  match=$(jq -c --arg album "$album" --arg artist "$artist" '
    (map(select(.name == $album and .artist == $artist)) + map(select(.name == $album))) | first // empty
  ' "$albums")
  if [ -z "$match" ]; then
    refresh_albums force
    echo "platine: album not in albums.json" >&2
    return 0
  fi
  id=$(jq -r '.id' <<<"$match")
  cover=$(jq -r '.cover // empty' <<<"$match")
  [[ $id =~ ^[A-Za-z0-9]{1,40}$ ]] || return 0
  [[ $cover =~ ^al-[A-Za-z0-9]{1,40}_[0-9a-f]{1,32}$ ]] || cover=""
  path=""
  if [ -n "$cover" ]; then
    # 1200 px covers (wall /h/): the lock, greeter and feuille show them large.
    path=$covers/$cover.h.jpg
    if [ ! -s "$path" ]; then
      if curl --fail -sS --proto '=https' --max-redirs 0 --max-time 10 --max-filesize 6000000 \
        -o "$path.tmp" -- "https://wall.int.abe.lc/wall/h/$cover.jpg"; then
        mv "$path.tmp" "$path"
      else
        rm -f "$path.tmp"
        echo "platine: cover unreachable" >&2
        path=""
      fi
    fi
  fi
  # Keep the 20 most recent covers: 1200 px ones weigh ~2 MB and this is RAM (tmpfs).
  find "$covers" -name '*.jpg' -printf '%T@ %p\n' | sort -rn | tail -n +21 | cut -d' ' -f2- | xargs -r rm -f
  # Tag text is untrusted: jq strips control and bidi characters and caps the length.
  jq -n --argjson m "$match" --arg track "$track" --arg status "$status" --arg cover "$path" '
    def clean: gsub("[\u0000-\u001f\u007f‪-‮⁦-⁩]"; "") | .[0:120];
    {album_id: $m.id, cover: $cover, album: ($m.name | clean), artist: ($m.artist | clean),
     year: $m.year, track: ($track | clean), status: ($status | clean)}
  ' >"$dir/now.json.tmp"
  mv "$dir/now.json.tmp" "$dir/now.json"
  details "$artist" "$album" "$track"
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

handle
# Debounce: a burst of track changes (fast "next") yields a single handle.
playerctl --player=Feishin --follow metadata --format '{{mpris:trackid}} {{status}}' |
  while read -r _; do
    while read -r -t 0.8 _; do :; done
    handle
  done
