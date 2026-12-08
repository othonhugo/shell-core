#!/usr/bin/env bash
# Example: Allocate an isolated 0700 ephemeral directory with `mktemp_dir`.

set -euo pipefail

ROOT_DIR="$(cd -- "$(dirname -- "${BASH_SOURCE[0]}")/../.." && pwd -P)"
# shellcheck source=/dev/null
source "${ROOT_DIR}/shell-core.sh"

workspace="$(mktemp_dir "myjob")"
trap 'remove_file "$workspace"' EXIT

printf 'Allocated workspace: %s\n' "$workspace"
printf '%s\n' "$workspace" | format_perms
