#!/usr/bin/env bash
# Example: Decompress a gzip stream back into plain data with `decompress_gzip`.

set -euo pipefail

ROOT_DIR="$(cd -- "$(dirname -- "${BASH_SOURCE[0]}")/../.." && pwd -P)"
# shellcheck source=/dev/null
source "${ROOT_DIR}/shell-core.sh"

payload="Round-trip payload verified through compress_gzip | decompress_gzip"

restored="$(printf '%s' "$payload" | compress_gzip | decompress_gzip)"
printf 'Restored output: %s\n' "$restored"
