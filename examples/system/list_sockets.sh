#!/usr/bin/env bash
# Example: Inspect listening and established network sockets with `list_sockets`.

set -euo pipefail

ROOT_DIR="$(cd -- "$(dirname -- "${BASH_SOURCE[0]}")/../.." && pwd -P)"
# shellcheck source=/dev/null
source "${ROOT_DIR}/shell-core.sh"

{ list_sockets listening || true; } | awk 'NR <= 10' | label "Listening Sockets (first 10)"
{ list_sockets established || true; } | awk 'NR <= 10' | label "Established Sockets (first 10)"
