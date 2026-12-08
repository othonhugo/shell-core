#!/usr/bin/env bash
# Shell evaluation and binary execution wrappers with safe path normalization and optional cleanup.

[ -n "${_ACL_EXEC_LOADED:-}" ] && return 0
_ACL_EXEC_LOADED=1

# Evaluate shell source code from the first argument or stdin within the current shell scope.
# Additional arguments after the code string remain accessible to the evaluated code as $1, $2, ...
# Usage: execute_source [code [args...]]
execute_source() {
    local code=""

    if [ $# -gt 0 ]; then
        code="$1"
        shift
    else
        code="$(cat 2>/dev/null)" || return 1
    fi

    [ -n "$code" ] || return 0
    eval "$code" 2>/dev/null
}

# Ensure a target binary is executable, invoke it with arguments, and optionally remove it afterward.
# Usage: execute_binary [--cleanup] [--] <filepath> [args...]
execute_binary() {
    local cleanup=0

    while [ $# -gt 0 ]; do
        case "$1" in
            --cleanup)
                cleanup=1
                shift
                ;;
            --)
                shift
                break
                ;;
            *)
                break
                ;;
        esac
    done

    local filepath="${1:-}"
    [ -n "$filepath" ] && [ -f "$filepath" ] || return 1
    shift

    # Prefix bare filenames with "./" to guarantee local execution rather than accidental PATH lookup.
    case "$filepath" in
        */*) ;;
        *) filepath="./${filepath}" ;;
    esac

    chmod +x -- "$filepath" 2>/dev/null

    # Return POSIX 126 (found but not executable, e.g., noexec mount) and honor cleanup if requested.
    if [ ! -x "$filepath" ]; then
        [ "$cleanup" -eq 1 ] && remove_file "$filepath"
        return 126
    fi

    "$filepath" "$@" 2>/dev/null
    local rc=$?

    [ "$cleanup" -eq 1 ] && remove_file "$filepath"

    return "$rc"
}
