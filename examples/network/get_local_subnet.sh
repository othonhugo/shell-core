#!/usr/bin/env bash
# Example: Discover the primary local IPv4 /24 subnet prefix with `get_local_subnet`.

set -euo pipefail

ROOT_DIR="$(cd -- "$(dirname -- "${BASH_SOURCE[0]}")/../.." && pwd -P)"
# shellcheck source=/dev/null
source "${ROOT_DIR}/shell-core.sh"

if subnet="$(get_local_subnet)"; then
    printf 'Primary IPv4 /24 prefix: %s (network %s.0/24)\n' "$subnet" "$subnet"
else
    printf 'No non-loopback IPv4 interface detected.\n'
fi
