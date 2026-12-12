#!/usr/bin/env bash
set +x
set -euo pipefail

source "$(dirname "${BASH_SOURCE[0]}")/gateway_http.sh"
gateway_options "$@"
if command -v python3 >/dev/null 2>&1; then
  gateway_request status | python3 -m json.tool
else
  gateway_request status
fi
