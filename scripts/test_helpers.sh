#!/usr/bin/env bash
# Offline tests. The HTTP helpers only see a local curl stand-in.
set -euo pipefail

root="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
tmp="$(mktemp -d "${TMPDIR:-/tmp}/gateway-helpers.XXXXXXXX")"
trap 'rm -rf -- "$tmp"' EXIT

fail() {
  printf '[ERROR] %s\n' "$1" >&2
  exit 1
}

unset GATEWAY_ADMIN_TOKEN PAYLOAD ANONYMOUS
mkdir -p "$tmp/model/scripts" "$tmp/model/assets" "$tmp/fail-bin"
cp "$root/scripts/init_gateway.sh" "$tmp/model/scripts/"
template="$tmp/model/assets/gateway-template"
"$root/scripts/init_gateway.sh" --path "$template" >/dev/null
for file in "$template"/src/*.ts; do
  name="src/${file##*/}"
  cmp -s "$file" "$root/assets/gateway-template/$name" || fail "An expected source was omitted"
  grep -Fxq "!$name" "$template/.dockerignore" || fail "A build source is missing"
done

mkdir "$template/tests/temp" "$template/auth_state"
touch "$template/.env" "$template/auth_state/session" "$template/src/local.ts" "$template/tests/temp/private"
generate() {
  "$tmp/model/scripts/init_gateway.sh" --path "$1" >/dev/null 2>&1
}

out="$tmp/output with spaces"
mkdir "$out"
printf '#!/bin/sh\nexit 5\n' >"$tmp/fail-bin/cp"
chmod +x "$tmp/fail-bin/cp"
if PATH="$tmp/fail-bin:$PATH" generate "$out"; then fail "Copy failure ignored"; fi
[[ -z "$(ls -A "$out")" ]] || fail "Partial template left behind"
generate "$out"
for file in .env auth_state src/local.ts tests/temp; do
  [[ ! -e "$out/$file" ]] || fail "A local file entered the distribution"
done
cmp -s "$template/package-lock.json" "$out/package-lock.json" || fail "Lock changed"
if generate "$out"; then fail "Nonempty destination accepted"; fi
mkdir "$tmp/hidden"
touch "$tmp/hidden/"$'\n'
if generate "$tmp/hidden"; then fail "A newline-only filename was ignored"; fi
[[ -f "$tmp/hidden/"$'\n' ]] || fail "An existing file changed"
mv "$template/src/index.ts" "$tmp/index.ts"
if generate "$tmp/missing"; then fail "Incomplete template accepted"; fi
ln -s "$tmp/index.ts" "$template/src/index.ts"
if generate "$tmp/linked"; then fail "Linked file accepted"; fi
echo "[OK] Template isolation, copy failure, retry and required files"

# Simulate a private output terminal even in CI. Only inert fixture text
# is written to the captured stream. Keep stdin for the test's consent choice.
python="$(command -v python3)"
with_terminal() {
  "$python" -c '
import errno, os, pty, subprocess, sys, termios
master, slave = pty.openpty()
attrs = termios.tcgetattr(slave)
attrs[1] &= ~termios.ONLCR
termios.tcsetattr(slave, termios.TCSANOW, attrs)
child = subprocess.Popen(sys.argv[1:], stdout=slave)
os.close(slave)
try:
    while True:
        try:
            data = os.read(master, 4096)
        except OSError as error:
            if error.errno == errno.EIO:
                break
            raise
        if not data:
            break
        sys.stdout.buffer.write(data)
finally:
    os.close(master)
sys.exit(child.wait())
' "$@"
}

# No real host, session, QR, bearer token or HTTP client is used here.
export REQUESTS="$tmp/requests"
mkdir "$tmp/mock"
cat > "$tmp/mock/curl" <<'MOCK'
#!/usr/bin/env bash
set -euo pipefail
[[ -z "${GATEWAY_ADMIN_TOKEN:-}" && -z "${gateway_token:-}" && "$*" != *TEST_VALUE* ]] || exit 91
if [[ "${ANONYMOUS:-}" != yes ]]; then
  [[ "$*" == *"--header @-"* ]] || exit 92
  IFS= read -r header
  [[ "$header" == "Authorization: Bearer TEST_VALUE" ]] || exit 93
fi
case "$*" in
  *"https://fixture.invalid/init"*)
    [[ "$*" == *'--data {"acceptRisk":true}'* ]] || exit 94
    echo init >> "$REQUESTS"
    printf '{"ok":true}' ;;
  *"https://fixture.invalid/qr"*)
    echo qr >> "$REQUESTS"
    case "${PAYLOAD:-}" in
      invalid) printf '{' ;;
      empty) printf '{"raw":"PRIVATE_FIELD"}' ;;
      controls) printf '%s' '{"ascii":"code\u001b[0m"}' ;;
      pending|connected) exit 22 ;;
      *)
        if [[ ! -f "$REQUESTS.ready" ]]; then touch "$REQUESTS.ready"; exit 22; fi
        printf '%s' '{"ascii":"line one\nline two","raw":"PRIVATE_FIELD"}' ;;
    esac ;;
  *"https://fixture.invalid/status"*)
    echo status >> "$REQUESTS"
    if [[ "${PAYLOAD:-}" == connected ]]; then
      printf '{"connection":"connected","number":"PRIVATE_FIELD"}'
    else
      printf '{"connection":"disconnected"}'
    fi ;;
  *) exit 95 ;;
esac
MOCK
printf '#!/bin/sh\nexit 0\n' > "$tmp/mock/sleep"
chmod +x "$tmp/mock/"*
export PATH="$tmp/mock:$PATH"
init="$root/scripts/gateway_init.sh"
status="$root/scripts/gateway_status.sh"
url=https://fixture.invalid/
printf 'no\n' | "$init" --url "$url" >"$tmp/out" 2>"$tmp/log"
"$init" --url "$url" </dev/null >"$tmp/out" 2>"$tmp/log"
[[ ! -e "$REQUESTS" ]] || fail "A declined request reached the client"
printf 'Yes\n' | GATEWAY_ADMIN_TOKEN=TEST_VALUE with_terminal bash -x "$init" --url "$url" >"$tmp/out" 2>"$tmp/log"
grep -qx 'init' "$REQUESTS" || fail "Initialization missing"
[[ "$(grep -cx 'qr' "$REQUESTS")" == 2 ]] || fail "Unexpected polling sequence"
[[ "$(cat "$tmp/out")" == $'line one\nline two' ]] || fail "Invalid rendering"
if grep -Eq 'PRIVATE_FIELD|TEST_VALUE|line one' "$tmp/log"; then fail "Private data in logs"; fi

if command -v node >/dev/null 2>&1; then
  mkdir "$tmp/node-only"
  for command in bash dirname node; do
    ln -s "$(command -v "$command")" "$tmp/node-only/$command"
  done
  printf 'y\n' | ANONYMOUS=yes PATH="$tmp/mock:$tmp/node-only" with_terminal "$init" --url "$url" >"$tmp/out" 2>"$tmp/log"
  [[ "$(cat "$tmp/out")" == $'line one\nline two' ]] || fail "Node fallback failed"
  echo "[OK] Node-only rendering"
fi

if printf 'y\n' | ANONYMOUS=yes "$init" --url "$url" >"$tmp/out" 2>"$tmp/log"; then
  fail "Rendered a QR on redirected output"
fi
[[ ! -s "$tmp/out" ]] || fail "Private rendering entered a redirected stream"
printf 'y\n' | PAYLOAD=connected "$init" --url "$url" --token TEST_VALUE >"$tmp/out" 2>"$tmp/log"
grep -qi 'connected' "$tmp/log" || fail "An existing session was missed"
if grep -q 'PRIVATE_FIELD' "$tmp/out" "$tmp/log"; then fail "Private status in logs"; fi

for payload in invalid empty controls pending; do
  if printf 'y\n' | PAYLOAD="$payload" with_terminal "$init" --url "$url" --token TEST_VALUE >"$tmp/out" 2>"$tmp/log"; then
    fail "Unavailable or incomplete response reported as success"
  fi
  [[ ! -s "$tmp/out" ]] || fail "Unexpected response body"
  if grep -Eq 'PRIVATE_FIELD|TEST_VALUE|Traceback' "$tmp/log"; then fail "Private diagnostic"; fi
done
grep -q 'Timed out' "$tmp/log" || fail "Polling was not bounded"
"$status" --url "$url" --token TEST_VALUE >"$tmp/out"
grep -q 'disconnected' "$tmp/out" || fail "Status response missing"
ANONYMOUS=yes "$status" --url "$url" >/dev/null
if "$status" --url "$url" --token $'bad\nheader' >/dev/null 2>&1; then fail "Multiline token accepted"; fi
echo "[OK] Consent, retry, private rendering, session reuse, timeout and status"
