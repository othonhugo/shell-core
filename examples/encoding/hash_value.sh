#!/usr/bin/env bash
# Example: Compute cryptographic digests across platforms with `hash_value`.

set -euo pipefail

ROOT_DIR="$(cd -- "$(dirname -- "${BASH_SOURCE[0]}")/../.." && pwd -P)"
# shellcheck source=/dev/null
source "${ROOT_DIR}/shell-core.sh"

printf 'Default (SHA-256) from arg:   %s\n' "$(hash_value "hello world")"
printf 'SHA-512 from piped stdin:     %s\n' "$(printf 'hello world' | hash_value -a sha512)"
printf 'MD5 from positional argument: %s\n' "$(hash_value -a md5 "hello world")"
