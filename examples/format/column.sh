#!/usr/bin/env bash
# Example: Align delimited tabular text with `column` (and its pure-AWK fallback).

set -euo pipefail

ROOT_DIR="$(cd -- "$(dirname -- "${BASH_SOURCE[0]}")/../.." && pwd -P)"
# shellcheck source=/dev/null
source "${ROOT_DIR}/shell-core.sh"

data="$(cat <<'EOF'
MODULE;UTILITY;FALLBACKS
encoding;encode_b64;base64 -> openssl -> python3 -> perl
network;fetch_url;curl -> wget -> python3
system;list_processes;ps -> /proc
EOF
)"

printf '%s\n' "$data" | column -t -s ';' | label "Aligned via column"
printf '%s\n' "$data" | _column_fallback -t -s ';' | label "Aligned via pure-AWK _column_fallback"
