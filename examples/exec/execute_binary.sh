#!/usr/bin/env bash
# Example: Make a local file executable, run it with arguments, and clean up with `execute_binary`.

set -euo pipefail

ROOT_DIR="$(cd -- "$(dirname -- "${BASH_SOURCE[0]}")/../.." && pwd -P)"
# shellcheck source=/dev/null
source "${ROOT_DIR}/shell-core.sh"

workdir="$(mktemp_dir "example_exec")"
trap 'remove_file "$workdir"' EXIT

script_path="${workdir}/hello_tool"
cat > "$script_path" <<'EOF'
#!/usr/bin/env bash
printf 'Executed %s with args: %s\n' "$(basename -- "$0")" "$*"
EOF
chmod 0600 "$script_path"

# 1. Automatically chmod +x and execute the target with arguments.
execute_binary "$script_path" --mode demo --count 3

# 2. Run once more and unlink the binary automatically afterward.
execute_binary --cleanup "$script_path" --final-run
printf 'File still exists after --cleanup: %s\n' "$([ -e "$script_path" ] && printf 'yes' || printf 'no')"
