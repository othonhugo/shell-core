#!/usr/bin/env bash
# Example: Suppress or surface internal helper diagnostics with `err`.

set -euo pipefail

ROOT_DIR="$(cd -- "$(dirname -- "${BASH_SOURCE[0]}")/../.." && pwd -P)"
# shellcheck source=/dev/null
source "${ROOT_DIR}/shell-core.sh"

printf '1. Default mode (ACL_DEBUG=0) — output is silenced:\n'
ACL_DEBUG=0 err "This diagnostic will not appear on stderr"
printf '   Exit status: %d\n\n' "$?"

printf '2. Debug mode (ACL_DEBUG=1) — diagnostic is emitted to stderr:\n'
ACL_DEBUG=1 err "Simulated internal fallback warning"
printf '   Exit status: %d\n' "$?"
