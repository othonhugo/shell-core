#!/usr/bin/env bash
# Example: Check command availability with `have`.

set -euo pipefail

ROOT_DIR="$(cd -- "$(dirname -- "${BASH_SOURCE[0]}")/../.." && pwd -P)"
# shellcheck source=/dev/null
source "${ROOT_DIR}/shell-core.sh"

for cmd in bash awk curl nonexistent_binary_xyz; do
    if have "$cmd"; then
        printf '[available] %s\n' "$cmd"
    else
        printf '[missing]   %s\n' "$cmd"
    fi
done
