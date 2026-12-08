#!/usr/bin/env bash
# Tabular alignment fallback and conditional section-header formatting utilities.

[ -n "${_ACL_FORMAT_LOADED:-}" ] && return 0
_ACL_FORMAT_LOADED=1

# Pure AWK implementation of `column -t` for minimal environments lacking util-linux/bsdmainutils.
_column_fallback() {
    local sep=""

    while [ $# -gt 0 ]; do
        case "$1" in
            -s)
                [ $# -ge 2 ] || break
                sep="$2"
                shift 2
                ;;
            -s*)
                sep="${1#-s}"
                shift
                ;;
            -t)
                shift
                ;;
            --)
                shift
                break
                ;;
            -*)
                shift
                ;;
            *)
                break
                ;;
        esac
    done

    # Escape regex metacharacters when a literal delimiter is supplied via -s.
    local awk_fs=""
    if [ -n "$sep" ]; then
        awk_fs="$(printf '%s' "$sep" | sed 's/[][\\.*+?^$(){}|]/\\&/g')"
    else
        awk_fs="[[:space:]]+"
    fi

    awk -F"$awk_fs" '
        {
            for (i = 1; i <= NF; i++) {
                if (length($i) > w[i]) w[i] = length($i)
                row[NR, i] = $i
            }
            if (NF > cols) cols = NF
            rows = NR
        }
        END {
            for (r = 1; r <= rows; r++) {
                for (c = 1; c <= cols; c++) {
                    if (c < cols) {
                        printf "%-*s  ", w[c], row[r, c]
                    } else {
                        printf "%s", row[r, c]
                    }
                }
                printf "\n"
            }
        }
    ' "$@" 2>/dev/null
}

# Polyfill the column command when unavailable in PATH (load-order independent).
command -v column >/dev/null 2>&1 || column() { _column_fallback "$@"; }

# Internal helper to render an uppercase underlined section header.
_print_label_header() {
    local title="$1"
    local upper=""
    upper="$(printf '%s' "$title" | tr '[:lower:]' '[:upper:]')"
    printf '\n%s\n' "$upper"
    printf '%*s\n' "${#title}" '' | tr ' ' '-'
    printf '\n'
}

# Print an uppercase underlined section header only when non-empty content is provided or piped.
# Usage: label <title> [content]
label() {
    local title="${1:-}" content="${2:-}" printed=0 line=""

    [ -n "$title" ] || return 1

    if [ -n "$content" ]; then
        _print_label_header "$title"
        printf '%s\n' "$content"
        return 0
    fi

    while IFS= read -r line || [ -n "$line" ]; do
        if [ "$printed" -eq 0 ]; then
            _print_label_header "$title"
            printed=1
        fi
        printf '%s\n' "$line"
    done
}
