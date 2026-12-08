#!/usr/bin/env bash
# Example: Resolve the current effective username with `get_current_user`.

set -euo pipefail

ROOT_DIR="$(cd -- "$(dirname -- "${BASH_SOURCE[0]}")/../.." && pwd -P)"
# shellcheck source=/dev/null
source "${ROOT_DIR}/shell-core.sh"

printf 'Resolved via get_current_user(): %s\n' "$(get_current_user)"
printf 'Pre-initialized CURRENT_USER:    %s\n' "${CURRENT_USER:-unset}"
