#!/usr/bin/env bash
# Example: Check TCP port reachability with `probe_tcp`.
# Usage: ./examples/network/probe_tcp.sh [host] [port] [timeout]

set -euo pipefail

ROOT_DIR="$(cd -- "$(dirname -- "${BASH_SOURCE[0]}")/../.." && pwd -P)"
# shellcheck source=/dev/null
source "${ROOT_DIR}/shell-core.sh"

host="${1:-127.0.0.1}"
port="${2:-22}"
timeout="${3:-1}"

if probe_tcp "$host" "$port" "$timeout"; then
    printf '[open]   %s:%s is reachable\n' "$host" "$port"
else
    printf '[closed] %s:%s did not respond within %ss\n' "$host" "$port" "$timeout"
fi

# Demonstrate input validation (ports outside 1..65535 return exit code 2).
rc=0
probe_tcp "$host" 99999 1 || rc=$?
printf 'Invalid port check returned exit code: %d\n' "$rc"
