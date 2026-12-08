#!/usr/bin/env bash
# Example: Inspect permissions and ownership (including dotfiles and spaced names) with `list_perms`.

set -euo pipefail

ROOT_DIR="$(cd -- "$(dirname -- "${BASH_SOURCE[0]}")/../.." && pwd -P)"
# shellcheck source=/dev/null
source "${ROOT_DIR}/shell-core.sh"

workdir="$(mktemp_dir "example_perms")"
trap 'remove_file "$workdir"' EXIT

printf 'secret\n' > "${workdir}/.hidden_config"
printf 'notes\n' > "${workdir}/file with spaces.txt"
chmod 0600 "${workdir}/.hidden_config"
chmod 0644 "${workdir}/file with spaces.txt"

list_perms "$workdir" | label "Directory Permissions"
