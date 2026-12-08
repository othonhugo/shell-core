#!/usr/bin/env bash
# Example: List running processes with automatic `/proc` fallback via `list_processes`.

set -euo pipefail

ROOT_DIR="$(cd -- "$(dirname -- "${BASH_SOURCE[0]}")/../.." && pwd -P)"
# shellcheck source=/dev/null
source "${ROOT_DIR}/shell-core.sh"

# Use awk instead of head to avoid SIGPIPE under `set -o pipefail`.
list_processes | awk 'NR <= 10' | label "Top 10 Process Entries"
