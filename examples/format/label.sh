#!/usr/bin/env bash
# Example: Print conditional uppercase underlined headers with `label`.

set -euo pipefail

ROOT_DIR="$(cd -- "$(dirname -- "${BASH_SOURCE[0]}")/../.." && pwd -P)"
# shellcheck source=/dev/null
source "${ROOT_DIR}/shell-core.sh"

# 1. Inline positional content.
label "System Identity" "Effective user: $(get_current_user)"

# 2. Piped multiline content.
printf 'Item A\nItem B\nItem C\n' | label "Piped Checklist"

# 3. Empty piped input suppresses the header completely.
printf '' | label "This Header Will Not Be Printed"
