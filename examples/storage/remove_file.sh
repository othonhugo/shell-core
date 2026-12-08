#!/usr/bin/env bash
# Example: Safely remove files and directories while blocking protected targets with `remove_file`.

set -euo pipefail

ROOT_DIR="$(cd -- "$(dirname -- "${BASH_SOURCE[0]}")/../.." && pwd -P)"
# shellcheck source=/dev/null
source "${ROOT_DIR}/shell-core.sh"

workdir="$(mktemp_dir "example_remove")"
artifact="${workdir}/artifact.tmp"
printf 'temporary data\n' > "$artifact"

# 1. Remove multiple paths cleanly.
remove_file "$artifact" "$workdir"
printf 'Workspace removed: %s\n' "$([ ! -e "$workdir" ] && printf 'yes' || printf 'no')"

# 2. Protected targets (/, ., ..) are safely refused.
printf 'Attempting protected target removal with ACL_DEBUG=1:\n'
ACL_DEBUG=1 remove_file "/" ".."
