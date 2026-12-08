#!/usr/bin/env bash
# Example: Format piped paths into semicolon-delimited permission rows with `format_perms`.

set -euo pipefail

ROOT_DIR="$(cd -- "$(dirname -- "${BASH_SOURCE[0]}")/../.." && pwd -P)"
# shellcheck source=/dev/null
source "${ROOT_DIR}/shell-core.sh"

workdir="$(mktemp_dir "example_fmt_perms")"
trap 'remove_file "$workdir"' EXIT

printf 'a\n' > "${workdir}/alpha.conf"
printf 'b\n' > "${workdir}/beta file.conf"
chmod 0644 "${workdir}/alpha.conf"
chmod 0750 "${workdir}/beta file.conf"

run_safe_find "$workdir" -type f \
    | format_perms \
    | column -t -s ';' \
    | label "Formatted File Permissions"
