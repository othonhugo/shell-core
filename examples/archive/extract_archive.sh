#!/usr/bin/env bash
# Example: Extract a `.tar.gz` archive from a file or piped stdin with `extract_archive`.

set -euo pipefail

ROOT_DIR="$(cd -- "$(dirname -- "${BASH_SOURCE[0]}")/../.." && pwd -P)"
# shellcheck source=/dev/null
source "${ROOT_DIR}/shell-core.sh"

workdir="$(mktemp_dir "example_extract")"
trap 'remove_file "$workdir"' EXIT

mkdir -p "${workdir}/src/nested"
printf 'extracted content\n' > "${workdir}/src/nested/data.txt"

# 1. Extract from a file on disk.
archive_dir "${workdir}/src" "${workdir}/bundle.tar.gz"
extract_archive "${workdir}/bundle.tar.gz" "${workdir}/from_file"
printf 'From file:  %s\n' "$(cat "${workdir}/from_file/nested/data.txt")"

# 2. Extract directly from a piped stdin stream ('-').
archive_dir "${workdir}/src" | extract_archive "-" "${workdir}/from_stdin"
printf 'From stdin: %s\n' "$(cat "${workdir}/from_stdin/nested/data.txt")"
