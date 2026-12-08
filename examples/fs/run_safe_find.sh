#!/usr/bin/env bash
# Example: Traverse directories safely with `run_safe_find` (isolating caller expressions).

set -euo pipefail

ROOT_DIR="$(cd -- "$(dirname -- "${BASH_SOURCE[0]}")/../.." && pwd -P)"
# shellcheck source=/dev/null
source "${ROOT_DIR}/shell-core.sh"

# Compound OR expressions are safely grouped so `-print` applies to every branch.
run_safe_find "$ROOT_DIR" -type f \( -name '*.sh' -o -name '*.md' \) \
    | awk 'NR <= 15' \
    | label "Repository Scripts & Docs (first 15)"
