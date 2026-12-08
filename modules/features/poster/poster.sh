# poster: the playing album as the wallpaper (laptop-stock 3.6).
# Follows MPRIS; on each new album, builds the blurred, grained cover with the sharp cover and
# its title in a corner, and hands it to awww. The last poster stays when nothing plays.
# Metadata and covers are untrusted: covers only from NAVIDROME (https) or the user's cache,
# text sanitised before ImageMagick, ImageMagick restricted by policy.xml (MAGICK_CONFIGURE_PATH).

state=${XDG_STATE_HOME:-$HOME/.local/state}/poster
out=$state/current.png
cache=$(realpath -m "$HOME/.cache")

# Text for -annotate: no control characters, 80 characters at most, % escaped (ImageMagick
# expands %[...]) and a leading @ escaped (it would read a file).
clean() {
  local s=${1//[$'\001'-$'\037']/}
  s=${s:0:80}
  s=${s//%/%%}
  [[ $s == @* ]] && s="\\$s"
  printf '%s' "$s"
}

# fetch URL DEST: copy the cover to DEST, or fail if its origin is not allowed.
fetch() {
  local url=$1 dest=$2 path
  case $url in
    file://*)
      path=${url#file://}
      path=$(printf '%b' "${path//%/\\x}")
      path=$(realpath -e -- "$path") || return 1
      [[ $path == "$cache"/* && -f $path ]] || return 1
      cp -- "$path" "$dest"
      ;;
    "$NAVIDROME"/*)
      curl -fsS --proto '=https' --max-time 10 --max-filesize 20000000 -o "$dest" -- "$url"
      ;;
    *) return 1 ;;
  esac
}

# render COVER ARTIST ALBUM: write the poster to $out (2560x1440, awww scales it per output).
render() {
  local cover=$1 artist album format
  artist=$(clean "$2")
  album=$(clean "$3")
  format=$(magick identify -format '%m' "${cover}[0]") || return 1
  [[ $format == JPEG || $format == PNG || $format == WEBP ]] || return 1
  # Blur at low resolution, then scale up: same look, a fraction of the time.
  magick "${cover}[0]" -resize 640x360^ -gravity center -extent 640x360 -blur 0x12 \
    -resize 2560x1440 -fill "#$BG" -colorize 55 -attenuate 0.35 +noise Gaussian \
    \( "${cover}[0]" -resize 480x480^ -gravity center -extent 480x480 \) \
    -gravity southeast -geometry +200+260 -compose over -composite \
    -font "$FONT_LIGHT" -pointsize 44 -fill "#$FG" -annotate +200+170 "$album" \
    -font "$FONT" -pointsize 22 -fill "#$GREY" -annotate +200+128 "$artist" \
    "$state/next.png" && mv -- "$state/next.png" "$out"
}

# refused URL: fail the self-test if fetch would accept URL. (A bare "! fetch" never trips set -e.)
refused() {
  if fetch "$1" /dev/null; then
    echo "poster: self-test accepted $1" >&2
    exit 1
  fi
}

self_test() {
  [[ $(clean '%[pixel:p]') == '%%[pixel:p]' ]]
  [[ $(clean '@/etc/passwd') == '\@/etc/passwd' ]]
  [[ $(clean $'a\nb\tc') == 'abc' ]]
  [[ $(clean "$(printf 'x%.0s' {1..200})") == "$(printf 'x%.0s' {1..80})" ]]
  refused 'file:///etc/passwd'
  refused 'file://%2Fetc%2Fpasswd'
  refused "file://$cache/../../etc/passwd"
  refused 'http://navidrome.abe.lc/cover'
  refused 'https://evil.example/cover'
  refused "$NAVIDROME.evil.example/cover"
  echo "poster: self-test passed"
}

if [[ ${1:-} == --self-test ]]; then
  self_test
  exit
fi

mkdir -p "$state"
work=$(mktemp -d)
trap 'rm -rf "$work"' EXIT
# First login: a plain background, so awww and swaylock always have an image.
[[ -s $out ]] || magick -size 2560x1440 "xc:#$BG" "$out"
until awww img --transition-type none "$out" 2>/dev/null; do sleep 1; done

last=
playerctl --follow metadata --format $'{{mpris:artUrl}}\t{{xesam:artist}}\t{{xesam:album}}' |
  while IFS=$'\t' read -r url artist album; do
    key="$artist/$album"
    [[ -n $url && $key != "$last" ]] || continue
    rm -f "$work/cover"
    if fetch "$url" "$work/cover" && render "$work/cover" "$artist" "$album"; then
      last=$key
      awww img --transition-type fade --transition-duration 0.4 "$out"
    fi
  done
