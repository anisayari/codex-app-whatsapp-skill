# Shared by the two HTTP helpers. Keep response bodies and headers out of traces.
set +x

gateway_usage() {
  echo "Usage: $0 --url <gateway-url> [--token <admin-token>]" >&2
  echo "Prefer GATEWAY_ADMIN_TOKEN to avoid putting the token on the command line." >&2
  exit 1
}

gateway_options() {
  gateway_url=""
  gateway_token="${GATEWAY_ADMIN_TOKEN:-}"
  unset GATEWAY_ADMIN_TOKEN
  while [[ $# -gt 0 ]]; do
    [[ $# -ge 2 && -n "$2" ]] || gateway_usage
    case "$1" in
      --url) gateway_url="${2%/}" ;;
      --token) gateway_token="$2" ;;
      *) gateway_usage ;;
    esac
    shift 2
  done
  export -n gateway_token
  case "$gateway_url" in
    https://?*|http://?*) ;;
    *) gateway_usage ;;
  esac
  if [[ "$gateway_token" == *$'\r'* || "$gateway_token" == *$'\n'* ]]; then
    echo "[ERROR] The admin token must be a single line." >&2
    exit 1
  fi
}

gateway_request() {
  local endpoint="$1"
  shift
  local options=(-q -fsS --connect-timeout 5 --max-time 15 --url "$gateway_url/$endpoint")
  if [[ -n "$gateway_token" ]]; then
    # curl 7.55+ can read request headers on stdin without including the token
    # in the curl command line or writing a temporary credential file.
    printf 'Authorization: Bearer %s\n' "$gateway_token" |
      curl "${options[@]}" --header @- "$@"
  else
    curl "${options[@]}" "$@" </dev/null
  fi
}
