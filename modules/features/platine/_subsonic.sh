# Navidrome (Subsonic API) with the owner's account, shared by the follower (platine) and the
# player client (platine-nd). The password stays in the sops file and in these processes: the
# per-request token goes to curl through stdin, never through argv.
nd=https://navidrome.abe.lc
nd_user=abelc
pass_file=${NAVIDROME_PASSWORD_FILE:-/run/secrets/api/navidrome}

# Prints "u=…&t=…&s=…&v=…&c=platine": the authentication part of a request (fresh salt each call).
subsonic_auth() {
  local salt token
  [ -r "$pass_file" ] || return 1
  salt=$(head -c 12 /dev/urandom | od -An -tx1 | tr -d ' \n')
  token=$(printf '%s%s' "$(<"$pass_file")" "$salt" | md5sum | cut -d' ' -f1)
  printf 'u=%s&t=%s&s=%s&v=1.16.1&c=platine' "$nd_user" "$token" "$salt"
}

subsonic() {
  local method=$1 query=$2 auth
  auth=$(subsonic_auth) || return 1
  printf 'url = "%s/rest/%s?%s&f=json&%s"\n' "$nd" "$method" "$auth" "$query" |
    curl --fail -sS --proto '=https' --max-redirs 0 --max-time 10 --max-filesize 6000000 -K -
}

# Tag text is untrusted: jq strips control and bidi characters and caps the length.
# shellcheck disable=SC2034 # used by the scripts this file is prepended to
clean='def clean: gsub("[\u0000-\u001f\u007f‪-‮⁦-⁩]"; "") | .[0:120];'

