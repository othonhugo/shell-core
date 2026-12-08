#!/usr/bin/env bash
# Ephemeral workspace resolution, temporary file management, and safe cleanup primitives.

[ -n "${_ACL_STORAGE_LOADED:-}" ] && return 0
_ACL_STORAGE_LOADED=1

# Resolve the first writable and traversable temporary directory on the host.
_resolve_writable_dir() {
    local -a candidates=()
    [ -n "${TMPDIR:-}" ] && candidates+=("$TMPDIR")
    candidates+=(/dev/shm /tmp /var/tmp .)

    local dir=""
    for dir in "${candidates[@]}"; do
        [ "$dir" != "/" ] && dir="${dir%/}"
        if [ -d "$dir" ] && [ -w "$dir" ] && [ -x "$dir" ]; then
            printf '%s\n' "$dir"
            return 0
        fi
    done

    return 1
}

# Create an isolated ephemeral directory with 0700 permissions and output its path.
# Usage: mktemp_dir [prefix]
mktemp_dir() {
    local prefix="${1:-declusor}"
    local base_dir="" target_dir=""

    base_dir="$(_resolve_writable_dir)" || return 1

    # Restrict permissions to owner-only without leaking umask changes to the caller.
    target_dir="$(
        umask 077
        if have mktemp; then
            mktemp -d "${base_dir}/.${prefix}.XXXXXX" 2>/dev/null && exit 0
        fi

        # Atomic mkdir loop prevents race conditions and symlink overwrites when mktemp is absent.
        local attempt=0 ts="" candidate=""
        ts="$(date +%s 2>/dev/null || printf '0')"
        while [ "$attempt" -lt 20 ]; do
            candidate="${base_dir}/.${prefix}_${$}_${ts}_${RANDOM}_${attempt}"
            if mkdir -- "$candidate" 2>/dev/null; then
                printf '%s\n' "$candidate"
                exit 0
            fi
            attempt=$((attempt + 1))
        done
        exit 1
    )" || return 1

    [ -n "$target_dir" ] && [ -d "$target_dir" ] || return 1
    printf '%s\n' "$target_dir"
}

# Write piped stdin data to a target file or a newly allocated ephemeral file and output its path.
# Usage: store_file [target_path]
store_file() {
    local target="${1:-}"
    local is_ephemeral=0

    if [ -z "$target" ]; then
        local base_dir=""
        base_dir="$(_resolve_writable_dir)" || return 1
        is_ephemeral=1

        target="$(
            umask 077
            if have mktemp; then
                mktemp "${base_dir}/declusor.XXXXXX" 2>/dev/null && exit 0
            fi

            # Atomic file creation via noclobber when mktemp is unavailable.
            set -o noclobber
            local attempt=0 ts="" candidate=""
            ts="$(date +%s 2>/dev/null || printf '0')"
            while [ "$attempt" -lt 20 ]; do
                candidate="${base_dir}/declusor_${$}_${ts}_${RANDOM}_${attempt}.tmp"
                if ( : > "$candidate" ) 2>/dev/null; then
                    printf '%s\n' "$candidate"
                    exit 0
                fi
                attempt=$((attempt + 1))
            done
            exit 1
        )" || return 1
    fi

    if ! cat > "$target" 2>/dev/null; then
        [ "$is_ephemeral" -eq 1 ] && rm -f -- "$target" 2>/dev/null
        return 1
    fi

    printf '%s\n' "$target"
}

# Safely remove one or more file or directory paths, refusing catastrophic root/relative targets.
# Usage: remove_file <path> [path...]
remove_file() {
    local path="" normalized=""

    for path in "$@"; do
        [ -n "$path" ] || continue

        # Collapse trailing slashes to detect root-level or current/parent directory traversal targets.
        normalized="$path"
        while [ "$normalized" != "/" ] && [ "${normalized%/}" != "$normalized" ]; do
            normalized="${normalized%/}"
        done

        case "$normalized" in
            '/'|'.'|'..'|'/.')
                err "Refusing to remove protected path: $path"
                continue
                ;;
        esac

        rm -rf -- "$path" 2>/dev/null
    done

    return 0
}
