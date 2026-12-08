#!/usr/bin/env bash
# Safe filesystem traversal and portable file permission inspection wrappers.

[ -n "${_ACL_FS_LOADED:-}" ] && return 0
_ACL_FS_LOADED=1

# Reusable find wrapper that prunes pseudo-filesystems, isolates caller expressions, and normalizes exit codes.
run_safe_find() {
    command -v find >/dev/null 2>&1 || return 127

    # Treat the first argument as the search root unless it starts a find expression.
    local root="/"
    if [ $# -gt 0 ]; then
        case "$1" in
            -*|'('|'!'|',') ;;
            *) root="$1"; shift ;;
        esac
    fi

    # Strip trailing slashes (except "/") so -path comparisons remain consistent.
    [ "$root" != "/" ] && root="${root%/}"

    # Baseline pseudo-filesystems and loopback/volatile paths that stall or pollute scans.
    local -a prune_expr=(
        -path '/proc' -o
        -path '/sys' -o
        -path '/dev' -o
        -path '/run' -o
        -path '/snap' -o
        -path '/var/run'
    )

    # Check whether the caller already provided an explicit action flag.
    local has_action=0
    local arg=""
    for arg in "$@"; do
        case "$arg" in
            -print|-print0|-printf|-ls|-exec|-execdir|-ok|-okdir|-delete)
                has_action=1
                break
                ;;
        esac
    done

    local -a cmd=(find "$root" '(' "${prune_expr[@]}" ')' -prune)

    if [ $# -gt 0 ]; then
        cmd+=(-o '(' "$@" ')')
        [ "$has_action" -eq 0 ] && cmd+=(-print)
    else
        cmd+=(-o -print)
    fi

    # Suppress permission noise; treat exit code 1 (partial traversal) as success for set -e safety.
    "${cmd[@]}" 2>/dev/null
    local rc=$?
    [ "$rc" -eq 1 ] && return 0
    return "$rc"
}

# Detect the installed stat dialect once ('gnu', 'bsd', or 'none').
_detect_stat_dialect() {
    if ! have stat; then
        printf 'none\n'
        return 0
    fi

    if stat -c '%A' / >/dev/null 2>&1; then
        printf 'gnu\n'
    elif stat -f '%Sp' / >/dev/null 2>&1; then
        printf 'bsd\n'
    else
        printf 'none\n'
    fi
}

# Format a single `ls -ld` output line while preserving filenames containing spaces.
_parse_ls_ld_line() {
    local sep="${1:- }"
    awk -v sep="$sep" '
        NF >= 9 {
            perms = $1
            owner = $3 ":" $4
            line = $0
            sub(/^([[:space:]]*[^[:space:]]+){8}[[:space:]]+/, "", line)
            printf "%s%s%s%s%s\n", perms, sep, owner, sep, line
        }
    '
}

# Inspect permissions and ownership of directory entries (including dotfiles and spaced paths).
# Usage: list_perms [target_path]
list_perms() {
    local target="${1:-.}"
    [ -e "$target" ] || return 1

    local find_printf_pattern='%-12M %u:%-10g %p\n'

    # Prefer GNU find -printf for single-process execution with full dotfile/space safety.
    if have find && find "$target" -maxdepth 0 -printf '' >/dev/null 2>&1; then
        find "$target" -maxdepth 1 -printf "$find_printf_pattern" 2>/dev/null
        return $?
    fi

    local dialect=""
    dialect="$(_detect_stat_dialect)"

    if [ "$dialect" = "gnu" ] && have find; then
        find "$target" -maxdepth 1 -exec stat -c '%-12A %U:%-10G %n' {} + 2>/dev/null
        return $?
    elif [ "$dialect" = "bsd" ] && have find; then
        find "$target" -maxdepth 1 -exec stat -f '%Sp %Su:%Sg %N' {} + 2>/dev/null
        return $?
    elif have find; then
        find "$target" -maxdepth 1 -exec ls -ld -- {} + 2>/dev/null | _parse_ls_ld_line " "
        return 0
    fi

    # Last-resort fallback without find.
    ls -ldA -- "$target" "$target"/* "$target"/.[!.]* "$target"/..?* 2>/dev/null | _parse_ls_ld_line " "
}

# Format file paths from stdin into semicolon-delimited 'Permissions;Owner:Group;Path' lines.
format_perms() {
    local dialect=""
    dialect="$(_detect_stat_dialect)"

    local path=""
    while IFS= read -r path || [ -n "$path" ]; do
        [ -n "$path" ] || continue
        case "$dialect" in
            gnu)
                stat -c '%A;%U:%G;%n' -- "$path" 2>/dev/null
                ;;
            bsd)
                stat -f '%Sp;%Su:%Sg;%N' -- "$path" 2>/dev/null
                ;;
            *)
                ls -ld -- "$path" 2>/dev/null | _parse_ls_ld_line ";"
                ;;
        esac
    done
}
