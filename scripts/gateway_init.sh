#!/usr/bin/env bash
set +x
set -euo pipefail

source "$(dirname "${BASH_SOURCE[0]}")/gateway_http.sh"
gateway_options "$@"

# The JSON response is data on stdin. Passing the program through the same
# stream would discard the response. Print only the terminal rendering.
if command -v python3 >/dev/null 2>&1; then
  parse_response() {
    python3 -c '
import json, sys
try:
    data = json.load(sys.stdin)
except (ValueError, RecursionError):
    sys.exit(1)
if not isinstance(data, dict):
    sys.exit(1)
if sys.argv[1] == "connected":
    sys.exit(0 if data.get("connection") == "connected" else 1)
text = data.get("ascii")
if not isinstance(text, str) or not text.strip():
    sys.exit(1)
if any(ord(c) < 32 and c not in "\n\t" for c in text):
    sys.exit(1)
try:
    print(text)
except UnicodeError:
    sys.exit(1)
' "$1"
  }
elif command -v node >/dev/null 2>&1; then
  parse_response() {
    node -e '
try {
  const data = JSON.parse(require("node:fs").readFileSync(0, "utf8"))
  if (process.argv[1] === "connected") process.exit(data?.connection === "connected" ? 0 : 1)
  const text = data?.ascii
  if (typeof text !== "string" || !text.trim()) process.exit(1)
  if (/[\x00-\x08\x0b-\x1f]/.test(text)) process.exit(1)
  console.log(text)
} catch { process.exit(1) }
' "$1"
  }
else
  echo "[ERROR] Install Python 3 or Node.js to display the terminal QR." >&2
  exit 1
fi

echo "⚠️  This gateway uses WhatsApp Web (non-official). It can be unstable and may lead to account restrictions." >&2
echo "📱 Use a dedicated number." >&2
if ! read -r -p "Do you accept this risk? (yes/no) " answer ||
   [[ ! "$answer" =~ ^[[:space:]]*[Yy]([Ee][Ss])?[[:space:]]*$ ]]; then
  echo "❌ Cancelled." >&2
  exit 0
fi

echo "Starting the gateway..." >&2
if ! gateway_request init --header "Content-Type: application/json" --data '{"acceptRisk":true}' >/dev/null; then
  echo "[ERROR] Check access and status. First setup requires an interactive terminal or a configured owner." >&2
  exit 1
fi

echo "Waiting for the QR..." >&2
deadline=$((SECONDS + 40))
for ((attempt=1; attempt<=40; attempt++)); do
  remaining=$((deadline - SECONDS))
  if ((remaining <= 0)); then break; fi
  if response="$(gateway_request qr --max-time "$remaining" 2>/dev/null)"; then
    if [[ ! -t 1 ]]; then
      echo "[ERROR] QR display requires a private terminal. Do not redirect this command." >&2
      exit 1
    fi
    if ! printf '%s' "$response" | parse_response render; then
      echo "[ERROR] The gateway did not return a readable terminal QR." >&2
      exit 1
    fi
    printf '\nQR ready. Scan it privately with WhatsApp.\n' >&2
    exit 0
  fi
  # A persisted session may connect directly without producing a QR.
  remaining=$((deadline - SECONDS))
  if ((remaining > 0 && (attempt == 1 || attempt % 5 == 0))) &&
     response="$(gateway_request status --max-time "$remaining" 2>/dev/null)" &&
     printf '%s' "$response" | parse_response connected; then
    printf '\nGateway connected. No QR required.\n' >&2
    exit 0
  fi
  if ((attempt < 40 && SECONDS < deadline)); then sleep 1; fi
  printf '.' >&2
done

printf '\nTimed out waiting for the QR. Check the gateway status.\n' >&2
exit 1
