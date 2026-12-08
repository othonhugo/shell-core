#!/usr/bin/env bash
# Example: Decode Base64 strings or piped streams back into raw bytes with `decode_b64`.

set -euo pipefail

ROOT_DIR="$(cd -- "$(dirname -- "${BASH_SOURCE[0]}")/../.." && pwd -P)"
# shellcheck source=/dev/null
source "${ROOT_DIR}/shell-core.sh"

encoded="aGVsbG8gc2hlbGwtY29yZQ=="

printf 'From positional argument: %s\n' "$(decode_b64 "$encoded")"

printf 'From piped stdin:         %s\n' "$(printf '%s' "$encoded" | decode_b64)"
