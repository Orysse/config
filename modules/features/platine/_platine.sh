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
