#!/usr/bin/env bash
# Example: Encode positional arguments or piped streams into single-line Base64 with `encode_b64`.

set -euo pipefail

ROOT_DIR="$(cd -- "$(dirname -- "${BASH_SOURCE[0]}")/../.." && pwd -P)"
# shellcheck source=/dev/null
source "${ROOT_DIR}/shell-core.sh"

printf 'From positional argument:\n'
encode_b64 "hello shell-core"

printf '\nFrom piped stdin:\n'
printf 'line 1\nline 2\n' | encode_b64
