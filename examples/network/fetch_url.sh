#!/usr/bin/env bash
# Example: Fetch HTTP/HTTPS content to stdout or a file with `fetch_url`.
# Usage: ./examples/network/fetch_url.sh [url]

set -euo pipefail

ROOT_DIR="$(cd -- "$(dirname -- "${BASH_SOURCE[0]}")/../.." && pwd -P)"
# shellcheck source=/dev/null
source "${ROOT_DIR}/shell-core.sh"

url="${1:-https://example.com}"
workdir="$(mktemp_dir "example_fetch")"
trap 'remove_file "$workdir"' EXIT

# 1. Fetch to stdout with custom headers and a 5-second timeout.
printf 'Fetching %s (first 5 lines):\n' "$url"
if body="$(fetch_url -X GET -H "User-Agent: shell-core-example" -H "Accept: text/html" -t 5 "$url")"; then
    printf '%s\n' "$body" | awk 'NR <= 5'
else
    printf '(Skipped: unable to reach %s — check network connectivity)\n' "$url"
fi

# 2. Download directly to a target file (partial artifacts are removed on failure).
target="${workdir}/page.html"
if fetch_url -t 5 "$url" "$target"; then
    printf '\nSaved %s bytes to %s\n' "$(wc -c < "$target" | tr -d '[:space:]')" "$target"
fi
