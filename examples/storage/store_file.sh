#!/usr/bin/env bash
# Example: Persist piped stdin to an ephemeral or explicit path with `store_file`.

set -euo pipefail

ROOT_DIR="$(cd -- "$(dirname -- "${BASH_SOURCE[0]}")/../.." && pwd -P)"
# shellcheck source=/dev/null
source "${ROOT_DIR}/shell-core.sh"

workdir="$(mktemp_dir "example_store")"
ephemeral_file=""
trap 'remove_file "$workdir" "$ephemeral_file"' EXIT

# 1. Allocate an ephemeral file automatically and print its path.
ephemeral_file="$(printf 'auto-allocated payload\n' | store_file)"
printf 'Ephemeral file: %s -> %s\n' "$ephemeral_file" "$(cat "$ephemeral_file")"

# 2. Write piped content to an explicit target path.
explicit_file="$(printf 'explicit target payload\n' | store_file "${workdir}/output.txt")"
printf 'Explicit file:  %s -> %s\n' "$explicit_file" "$(cat "$explicit_file")"
