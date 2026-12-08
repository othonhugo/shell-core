#!/usr/bin/env bash
# shell-core entrypoint: dynamically loads all ACL modules and exposes the
# `shell-core` command for live, comment-driven documentation lookup.

SHELL_CORE_VERSION="0.1.0"

# Resolve the real directory containing this script (following symlinks portably).
_shell_core_resolve_root() {
    local src="${BASH_SOURCE[0]}"
    local dir=""

    while [ -L "$src" ]; do
        dir="$(cd -P -- "$(dirname -- "$src")" 2>/dev/null && pwd -P)" || return 1
        src="$(readlink -- "$src" 2>/dev/null)" || break
        case "$src" in
            /*) ;;
            *) src="${dir}/${src}" ;;
        esac
    done

    cd -P -- "$(dirname -- "$src")" 2>/dev/null && pwd -P
}

# Resolve the directory containing the ACL modules (prefers lib/, falls back to acl/).
_shell_core_resolve_lib_dir() {
    local root="$1"

    if [ -n "${SHELL_CORE_LIB_DIR:-}" ] && [ -d "$SHELL_CORE_LIB_DIR" ]; then
        printf '%s\n' "$SHELL_CORE_LIB_DIR"
        return 0
    fi

    if [ -d "${root}/lib" ]; then
        printf '%s\n' "${root}/lib"
    elif [ -d "${root}/acl" ]; then
        printf '%s\n' "${root}/acl"
    else
        return 1
    fi
}

# Return the ordered list of loadable module paths (core.sh first, then sorted).
_shell_core_module_files() {
    local lib_dir="${SHELL_CORE_LIB_DIR:-}"
    [ -d "$lib_dir" ] || return 1

    if [ -f "${lib_dir}/core.sh" ]; then
        printf '%s\n' "${lib_dir}/core.sh"
    fi

    local mod="" base=""
    for mod in "${lib_dir}"/*.sh; do
        [ -f "$mod" ] || continue
        base="$(basename -- "$mod")"
        case "$base" in
            core.sh|init.sh) continue ;;
        esac
        printf '%s\n' "$mod"
    done
}

# Dynamically extract documentation comments directly above functions, variables,
# and module headers using portable POSIX AWK (compatible with GNU, BSD, mawk, BusyBox).
# Modes: modules | list | doc | search
_shell_core_extract_docs() {
    local mode="$1"
    local query="${2:-}"
    local show_all="${3:-0}"

    local -a files=()
    local mod=""
    while IFS= read -r mod; do
        [ -n "$mod" ] && files+=("$mod")
    done < <(_shell_core_module_files)

    [ "${#files[@]}" -gt 0 ] || return 1

    awk \
        -v mode="$mode" \
        -v query="$query" \
        -v show_all="$show_all" '
    function basename(path,    parts, n) {
        n = split(path, parts, "/")
        return parts[n]
    }
    function modname(path,    b) {
        b = basename(path)
        sub(/\.sh$/, "", b)
        return b
    }
    function trim(s) {
        sub(/^[[:space:]]+/, "", s)
        sub(/[[:space:]]+$/, "", s)
        return s
    }
    function first_line(text,    idx) {
        idx = index(text, "\n")
        return (idx > 0) ? substr(text, 1, idx - 1) : text
    }
    function record_symbol(kind, name, sig, doc_text,    summary, haystack) {
        if (show_all == 0 && substr(name, 1, 1) == "_") return
        if (doc_text == "") doc_text = "(no description)"
        summary = first_line(doc_text)

        if (mode == "list") {
            if (query != "" && cur_mod != query && (cur_mod ".sh") != query) return
            if (cur_mod != last_mod) {
                if (last_mod != "") printf "\n"
                printf "[%s]\n", cur_mod
                last_mod = cur_mod
            }
            printf "  %-4s %-22s %s\n", kind, name, summary
            found = 1
        } else if (mode == "doc") {
            if (name != query) return
            printf "Symbol:  %s (%s)\n", name, (kind == "fn" ? "function" : "variable")
            printf "Module:  %s (%s:%d)\n", cur_mod, FILENAME, FNR
            if (sig != "") printf "Defined: %s\n", sig
            printf "\n%s\n", doc_text
            found = 1
        } else if (mode == "search") {
            haystack = tolower(cur_mod " " name " " doc_text)
            if (index(haystack, tolower(query)) > 0) {
                printf "%-10s %-4s %-22s %s\n", cur_mod, kind, name, summary
                found = 1
            }
        }
    }

    FNR == 1 {
        if (mode == "modules" && prev_mod != "") {
            printf "  %-12s %s\n", prev_mod, (prev_mod_desc != "" ? prev_mod_desc : "(no description)")
            found = 1
        }
        cur_mod = modname(FILENAME)
        prev_mod = cur_mod
        prev_mod_desc = ""
        in_header = 1
        doc = ""
    }

    # Skip shebang lines.
    FNR == 1 && /^#!/ { next }

    # Blank lines terminate header comments and detach preceding comments from symbols.
    /^[[:space:]]*$/ {
        in_header = 0
        doc = ""
        next
    }

    # Collect comment blocks while ignoring shellcheck directives and banner dividers.
    /^[[:space:]]*#/ {
        line = $0
        if (line ~ /^[[:space:]]*#[[:space:]]*shellcheck[[:space:]]/) next
        if (line ~ /^[[:space:]]*#[[:space:]]*[=-]{4,}[[:space:]]*$/) next

        sub(/^[[:space:]]*#[[:space:]]?/, "", line)

        if (in_header == 1 && prev_mod_desc == "" && line != "") {
            prev_mod_desc = line
            next
        }

        doc = (doc == "") ? line : (doc "\n" line)
        next
    }

    # Standard function declarations: foo() { ... } or function foo { ... }
    /^[a-zA-Z_][a-zA-Z0-9_-]*[[:space:]]*\(\)/ {
        in_header = 0
        sym = $0
        sub(/[[:space:]]*\(\).*$/, "", sym)
        record_symbol("fn", sym, sym "()", doc)
        doc = ""
        next
    }

    /^function[[:space:]]+[a-zA-Z_][a-zA-Z0-9_-]*/ {
        in_header = 0
        sym = $0
        sub(/^function[[:space:]]+/, "", sym)
        sub(/[[:space:]({].*$/, "", sym)
        record_symbol("fn", sym, sym "()", doc)
        doc = ""
        next
    }

    # Conditional polyfill functions: command -v foo >/dev/null 2>&1 || foo() { ... }
    /\|\|[[:space:]]*[a-zA-Z_][a-zA-Z0-9_-]*[[:space:]]*\(\)/ {
        in_header = 0
        sym = $0
        sub(/^.*\|\|[[:space:]]*/, "", sym)
        sub(/[[:space:]]*\(\).*$/, "", sym)
        record_symbol("fn", sym, trim($0), doc)
        doc = ""
        next
    }

    # Top-level uppercase variables (e.g., CURRENT_USER=... or export VAR=...).
    /^(export[[:space:]]+)?[A-Z_][A-Z0-9_]*=/ {
        in_header = 0
        raw = $0
        sym = raw
        sub(/^export[[:space:]]+/, "", sym)
        sub(/=.*$/, "", sym)
        record_symbol("var", sym, trim(raw), doc)
        doc = ""
        next
    }

    # Any other code line resets pending doc comments.
    {
        in_header = 0
        doc = ""
    }

    END {
        if (mode == "modules" && prev_mod != "") {
            printf "  %-12s %s\n", prev_mod, (prev_mod_desc != "" ? prev_mod_desc : "(no description)")
            found = 1
        }
        exit (found ? 0 : 1)
    }
    ' "${files[@]}"
}

# Print CLI usage for the `shell-core` helper command.
_shell_core_usage() {
    cat <<EOF
shell-core ${SHELL_CORE_VERSION} — Modular Bash Anti-Corruption Layer (ACL) library

Usage:
  shell-core help [symbol]          Show general help or detailed docs for a function/variable
  shell-core list [--all] [module]  List public functions & variables (optionally by module)
  shell-core modules                List available ACL modules and descriptions
  shell-core search [--all] <term>  Search symbol names and doc comments
  shell-core version                Print library version and resolved paths
  shell-core <symbol>               Shortcut for: shell-core help <symbol>

Environment:
  SHELL_CORE_LIB_DIR   Override module directory (default: lib/ or acl/)
  ACL_DEBUG=1          Emit suppressed internal helper errors to stderr
EOF
}

# Interactive help and introspection command for shell-core.
shell-core() {
    local cmd="${1:-help}"
    local show_all=0
    local target=""

    case "$cmd" in
        -h|--help|help)
            shift || true
            if [ $# -eq 0 ]; then
                _shell_core_usage
                printf '\nModules (%s):\n' "${SHELL_CORE_LIB_DIR:-unknown}"
                _shell_core_extract_docs "modules" "" 0 || true
                return 0
            fi
            if [ "$1" = "--all" ]; then
                show_all=1
                shift
            fi
            target="${1:-}"
            [ -n "$target" ] || { _shell_core_usage; return 0; }
            if ! _shell_core_extract_docs "doc" "$target" "$show_all"; then
                printf 'shell-core: symbol not found: %s\n' "$target" >&2
                printf 'Tip: run `shell-core list` or `shell-core search %s`.\n' "$target" >&2
                return 1
            fi
            ;;

        list|ls)
            shift
            if [ "${1:-}" = "--all" ]; then
                show_all=1
                shift
            fi
            target="${1:-}"
            if ! _shell_core_extract_docs "list" "$target" "$show_all"; then
                printf 'shell-core: no symbols found%s\n' "${target:+ in module '$target'}" >&2
                return 1
            fi
            ;;

        modules|mods)
            printf 'Loaded modules from %s:\n\n' "${SHELL_CORE_LIB_DIR:-unknown}"
            _shell_core_extract_docs "modules" "" 0
            ;;

        search|find)
            shift
            if [ "${1:-}" = "--all" ]; then
                show_all=1
                shift
            fi
            target="${1:-}"
            if [ -z "$target" ]; then
                printf 'Usage: shell-core search [--all] <term>\n' >&2
                return 2
            fi
            if ! _shell_core_extract_docs "search" "$target" "$show_all"; then
                printf 'shell-core: no matches for "%s"\n' "$target" >&2
                return 1
            fi
            ;;

        doc|show)
            shift
            shell-core help "$@"
            ;;

        -v|--version|version)
            printf 'shell-core %s\n' "$SHELL_CORE_VERSION"
            printf 'root: %s\n' "${SHELL_CORE_ROOT:-unknown}"
            printf 'lib:  %s\n' "${SHELL_CORE_LIB_DIR:-unknown}"
            ;;

        *)
            # Allow `shell-core <function_or_var>` as a direct shortcut for help.
            if _shell_core_extract_docs "doc" "$cmd" 1; then
                return 0
            fi
            printf 'shell-core: unknown command or symbol: %s\n' "$cmd" >&2
            printf 'Run `shell-core help` for usage.\n' >&2
            return 1
            ;;
    esac
}

# Initialize library paths and load all ACL modules once per shell session.
_shell_core_init() {
    [ -n "${_SHELL_CORE_LOADED:-}" ] && return 0

    SHELL_CORE_ROOT="$(_shell_core_resolve_root)" || return 1
    SHELL_CORE_LIB_DIR="$(_shell_core_resolve_lib_dir "$SHELL_CORE_ROOT")" || {
        printf 'shell-core: could not locate module directory (lib/ or acl/) under %s\n' "$SHELL_CORE_ROOT" >&2
        return 1
    }

    local mod=""
    while IFS= read -r mod; do
        [ -n "$mod" ] || continue
        # shellcheck source=/dev/null
        source "$mod" || return 1
    done < <(_shell_core_module_files)

    _SHELL_CORE_LOADED=1
}

# Load modules automatically when sourced; execute CLI directly when invoked as a script.
if [ "${BASH_SOURCE[0]}" != "$0" ]; then
    _shell_core_init
else
    SHELL_CORE_ROOT="$(_shell_core_resolve_root)" || exit 1
    SHELL_CORE_LIB_DIR="$(_shell_core_resolve_lib_dir "$SHELL_CORE_ROOT")" || {
        printf 'shell-core: could not locate module directory (lib/ or acl/)\n' >&2
        exit 1
    }
    shell-core "$@"
fi
