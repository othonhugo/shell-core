#!/usr/bin/env bash
# Example: Evaluate shell snippets in the current scope with `execute_source`.

set -euo pipefail

ROOT_DIR="$(cd -- "$(dirname -- "${BASH_SOURCE[0]}")/../.." && pwd -P)"
# shellcheck source=/dev/null
source "${ROOT_DIR}/shell-core.sh"

# 1. Evaluate a code string with forwarded positional arguments ($1, $2).
execute_source 'printf "Greeting: %s, %s!\n" "$1" "$2"' "Hello" "shell-core"

# 2. Evaluate stdin via redirection (not a pipe, which runs in a subshell)
#    so variable updates persist in the current shell scope.
DYNAMIC_VAR=""
execute_source <<'EOF'
DYNAMIC_VAR="set_from_stdin"
EOF
printf 'DYNAMIC_VAR is now: %s\n' "$DYNAMIC_VAR"