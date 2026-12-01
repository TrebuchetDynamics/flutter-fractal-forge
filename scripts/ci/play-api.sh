#!/usr/bin/env bash
# Shared Google Play (Android Publisher v3) helpers. Source this file; it does
# not run anything on its own.
#
# The named Play operations here only read resources or open/delete a throwaway
# edit. The authorized curl wrapper sends the request provided by its caller;
# upload, commit and listing changes are defined only in build-upload-playstore.sh.
#
# Credentials come from PLAY_SERVICE_ACCOUNT_JSON. The signing key, assertion
# and authorization header never go on an external command line.

PLAY_API_BASE="https://androidpublisher.googleapis.com/androidpublisher/v3/applications"

play_require_tools() {
  local tool
  for tool in curl openssl python3 timeout; do
    command -v "$tool" >/dev/null 2>&1 || {
      echo "required tool unavailable: $tool" >&2
      return 2
    }
  done
}

play_key_json() {
  printf '%s\n' "${PLAY_SERVICE_ACCOUNT_JSON:-play-console-upload/play-service-account.json}"
}

play_package_name() {
  printf '%s\n' "${PLAY_PACKAGE_NAME:-com.trebuchetdynamics.fractal.forge}"
}

play_track() {
  printf '%s\n' "${PLAY_TRACK:-production}"
}

play_api_url() {
  printf '%s/%s' "$PLAY_API_BASE" "$(play_package_name)"
}

_b64url() {
  openssl base64 -A | tr '+/' '-_' | tr -d '='
}

# Echo a bearer token for the configured service account.
play_access_token() (
  set -o pipefail
  umask 077
  local key_json work key_file client_email now header payload signature
  local token_response access_token
  play_require_tools || return 2
  key_json="$(play_key_json)"
  [[ -f "$key_json" ]] || {
    echo "Play service account JSON unavailable: $key_json" >&2
    return 2
  }
  work="$(mktemp -d)" || return 2
  trap 'rm -rf -- "$work"' EXIT
  key_file="$work/key"
  python3 - "$key_json" "$key_file" <<'PY' || { echo "Play service account JSON is not readable" >&2; return 2; }
import json, pathlib, sys
pathlib.Path(sys.argv[2]).write_text(json.load(open(sys.argv[1], encoding="utf-8"))["private_key"])
PY
  client_email="$(python3 -c 'import json,sys; print(json.load(open(sys.argv[1], encoding="utf-8")).get("client_email", ""))' "$key_json" 2>/dev/null)"
  if [[ -z "$client_email" ]]; then
    echo "Play service account client_email missing" >&2
    return 2
  fi
  now="$(date +%s)" || return 2
  header="$(printf '%s' '{"alg":"RS256","typ":"JWT"}' | _b64url)" || return 2
  payload="$(CLIENT_EMAIL="$client_email" NOW="$now" python3 - <<'PY'
import base64, json, os
body = {"iss": os.environ["CLIENT_EMAIL"],
        "scope": "https://www.googleapis.com/auth/androidpublisher",
        "aud": "https://oauth2.googleapis.com/token",
        "iat": int(os.environ["NOW"]), "exp": int(os.environ["NOW"]) + 3600}
print(base64.urlsafe_b64encode(json.dumps(body, separators=(",", ":")).encode()).decode().rstrip("="))
PY
)" || return 2
  if ! signature="$(printf '%s' "$header.$payload" | openssl dgst -sha256 -sign "$key_file" -binary | _b64url)"; then
    echo "could not sign the Play service-account assertion" >&2
    return 2
  fi
  rm -f -- "$key_file"
  printf '%s' "$header.$payload.$signature" > "$work/assertion" || return 2
  # Curl parses '=' before '@' here; redirect the private file so any TMPDIR works.
  if ! token_response="$(timeout --foreground --verbose --kill-after=5s 60s \
      curl -fsS -X POST 'https://oauth2.googleapis.com/token' \
      -H 'Content-Type: application/x-www-form-urlencoded' \
      --data-urlencode 'grant_type=urn:ietf:params:oauth:grant-type:jwt-bearer' \
      --data-urlencode 'assertion@/dev/stdin' < "$work/assertion")"; then
    echo "could not exchange the Play service-account assertion for a token" >&2
    return 2
  fi
  access_token="$(printf '%s' "$token_response" | python3 -c 'import json,sys; print(json.load(sys.stdin)["access_token"])' 2>/dev/null)" || {
    echo "Play token response did not contain access_token" >&2
    return 2
  }
  printf '%s\n' "$access_token"
)

# Run curl with a bearer token read from a private, per-request header file.
play_authorized_curl() (
  local token="$1" header_file
  shift
  umask 077
  header_file="$(mktemp)" || return 2
  trap 'rm -f -- "$header_file"' EXIT
  printf 'Authorization: Bearer %s\n' "$token" > "$header_file" || return 2
  # Allow time for bundle uploads without keeping the header indefinitely.
  timeout --foreground --verbose --kill-after=5s 1800s curl -H "@$header_file" "$@"
)

# Echo a fresh edit id for token $1.
play_open_edit() {
  local token="$1"
  [[ -n "$token" ]] || { echo "play_open_edit requires a token" >&2; return 2; }
  play_authorized_curl "$token" -fsS -X POST \
    -H 'Content-Type: application/json' -d '{}' "$(play_api_url)/edits" |
    python3 -c 'import json,sys; print(json.load(sys.stdin)["id"])'
}

# Delete edit $2 with token $1; failures are not fatal because edits expire.
play_discard_edit() {
  local token="$1" edit="$2"
  [[ -n "$token" && -n "$edit" ]] || return 0
  play_authorized_curl "$token" -fsS -X DELETE "$(play_api_url)/edits/$edit" >/dev/null 2>&1 || true
}

# Echo the JSON resource at /edits/<edit><suffix> with token $1.
play_get() {
  local token="$1" edit="$2" suffix="$3"
  [[ -n "$token" && -n "$edit" ]] || { echo "play_get requires a token and edit" >&2; return 2; }
  play_authorized_curl "$token" -fsS "$(play_api_url)/edits/$edit$suffix"
}
