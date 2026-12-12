#!/usr/bin/env bash
set -euo pipefail

usage() {
  echo "Usage: $0 --path <output-dir>" >&2
  exit 1
}

OUTPUT_DIR=""

while [[ $# -gt 0 ]]; do
  case "$1" in
    --path)
      [[ $# -ge 2 ]] || usage
      OUTPUT_DIR="${2:-}"
      shift 2
      ;;
    *)
      usage
      ;;
  esac
done

[[ -n "$OUTPUT_DIR" ]] || usage

ROOT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
TEMPLATE_DIR="$ROOT_DIR/assets/gateway-template"

# Verify the distribution before creating anything. Copying src/ recursively
# would also publish scratch files, local overrides and nested session data.
files=(
  .dockerignore .env.example .gitignore Dockerfile README.md docker-compose.yml
  package.json package-lock.json tsconfig.json
  src/cli.ts src/codex-replier.ts src/config.ts src/http-server.ts src/index.ts
  src/onboarding.ts src/owner-store.ts src/qr.ts src/qrcode-terminal.d.ts src/replier.ts
  src/status-store.ts src/types.ts src/whatsapp-gateway.ts
  tests/owner.test.cjs tests/onboarding.test.cjs
)
for directory in "$TEMPLATE_DIR" "$TEMPLATE_DIR/src" "$TEMPLATE_DIR/tests"; do
  if [[ ! -d "$directory" || -L "$directory" ]]; then
    echo "[ERROR] Missing or linked template directory: $directory" >&2
    exit 1
  fi
done
for file in "${files[@]}"; do
  if [[ ! -f "$TEMPLATE_DIR/$file" || -L "$TEMPLATE_DIR/$file" ]]; then
    echo "[ERROR] Missing or linked template file: $file" >&2
    exit 1
  fi
done

umask 077
mkdir -p -- "$OUTPUT_DIR"
OUTPUT_DIR="$(cd -- "$OUTPUT_DIR" && pwd -P)"
shopt -s dotglob nullglob
existing=("$OUTPUT_DIR"/*)
if [[ ! -r "$OUTPUT_DIR" || ${#existing[@]} -ne 0 ]]; then
  echo "[ERROR] Output directory is not empty or readable: $OUTPUT_DIR" >&2
  exit 2
fi

# Stage every copy before publishing. A read or disk error leaves the output
# empty so the same command can be retried after the underlying issue is fixed.
stage="$(mktemp -d "$OUTPUT_DIR/.gateway-template.XXXXXXXX")"
trap 'rm -rf -- "$stage"' EXIT
mkdir -- "$stage/src" "$stage/tests"
for file in "${files[@]}"; do
  cp -- "$TEMPLATE_DIR/$file" "$stage/$file"
done
for item in "$stage"/*; do
  target="$OUTPUT_DIR/${item##*/}"
  if [[ -e "$target" || -L "$target" ]]; then
    echo "[ERROR] Output directory changed during generation." >&2
    exit 2
  fi
  mv -n -- "$item" "$OUTPUT_DIR/"
  if [[ -e "$item" ]]; then
    echo "[ERROR] Could not publish ${item##*/} without overwriting an existing file." >&2
    exit 2
  fi
done

printf -v quoted_path '%q' "$OUTPUT_DIR"
cat <<MSG
[OK] Gateway template created at: $quoted_path

Next steps:
  cd $quoted_path
  cp .env.example .env
  npm ci
  npm run dev

Then type /init in the CLI and scan the QR.
MSG
