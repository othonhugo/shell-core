#!/usr/bin/env bash
# Example: Package a directory into a `.tar.gz` file or stdout stream with `archive_dir`.

set -euo pipefail

ROOT_DIR="$(cd -- "$(dirname -- "${BASH_SOURCE[0]}")/../.." && pwd -P)"
# shellcheck source=/dev/null
source "${ROOT_DIR}/shell-core.sh"

workdir="$(mktemp_dir "example_archive")"
trap 'remove_file "$workdir"' EXIT

mkdir -p "${workdir}/project/config"
printf 'app=shell-core\n' > "${workdir}/project/config/app.conf"
printf 'hello world\n' > "${workdir}/project/README.txt"

# 1. Write compressed archive directly to a target file.
archive_file="${workdir}/project.tar.gz"
archive_dir "${workdir}/project" "$archive_file"
printf 'Created archive file: %s (%s bytes)\n' \
    "$archive_file" \
    "$(wc -c < "$archive_file" | tr -d '[:space:]')"

# 2. Stream compressed archive to stdout (useful for piping or hashing).
stream_hash="$(archive_dir "${workdir}/project" | hash_value -a sha256)"
printf 'Streamed archive SHA-256: %s\n' "$stream_hash"
