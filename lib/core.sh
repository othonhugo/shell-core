#!/usr/bin/env bash
# Core capability discovery, quiet error handling, and shared input-stream primitives.

[ -n "${_ACL_CORE_LOADED:-}" ] && return 0
_ACL_CORE_LOADED=1

# Silently swallow internal helper errors by default; emit diagnostics to stderr if ACL_DEBUG=1.
err() {
    if [ "${ACL_DEBUG:-0}" -eq 1 ] && [ $# -gt 0 ]; then
        printf '[acl:err] %s\n' "$*" >&2
    fi
    return 0
}

# Check whether a command, builtin, or binary is available in the current environment.
have() {
    [ -n "${1:-}" ] && command -v "$1" >/dev/null 2>&1
}

# Emit the first positional argument if provided, otherwise forward piped stdin untouched.
_acl_read_input() {
    if [ $# -gt 0 ]; then
        printf '%s' "$1"
    else
        cat
    fi
}
