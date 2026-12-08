#!/usr/bin/env bash
# Example: Compress a string or stream with `compress_gzip`.

set -euo pipefail

ROOT_DIR="$(cd -- "$(dirname -- "${BASH_SOURCE[0]}")/../.." && pwd -P)"
# shellcheck source=/dev/null
source "${ROOT_DIR}/shell-core.sh"

payload="shell-core portable gzip stream payload — repeated repeated repeated"
compressed_b64="$(compress_gzip "$payload" | encode_b64)"
byte_count="$(printf '%s' "$payload" | compress_gzip | wc -c | tr -d '[:space:]')"

printf 'Original size:   %d bytes\n' "${#payload}"
printf 'Compressed size: %s bytes\n' "$byte_count"
printf 'Base64 preview:  %s\n' "$compressed_b64"
