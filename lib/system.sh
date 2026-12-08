#!/usr/bin/env bash
# User identity resolution, process listing, and network socket inspection wrappers.

[ -n "${_ACL_SYSTEM_LOADED:-}" ] && return 0
_ACL_SYSTEM_LOADED=1

# Resolves the current effective username via a multi-tier fallback chain, defaulting to the numeric EUID.
get_current_user() {
    local user=""
    local euid=""

    # 1. POSIX standard. Resolves the Effective UID (EUID) via NSS (/etc/passwd, LDAP, SSSD).
    # Most reliable primary source after context switches such as sudo or su.
    user="$(id -un 2>/dev/null)" && [ -n "$user" ] && { printf '%s\n' "$user"; return 0; }

    # 2. GNU/BSD utility equivalent to "id -un".
    # Fallback when the "id" binary is missing or restricted in PATH.
    user="$(whoami 2>/dev/null)" && [ -n "$user" ] && { printf '%s\n' "$user"; return 0; }

    # 3. Process table lookup for the current shell PID ($$).
    # Works under a clean environment (env -i), but depends on procps or BusyBox ps.
    user="$(ps -o user= -p $$ 2>/dev/null | tr -d '[:space:]')"
    [ -n "$user" ] && { printf '%s\n' "$user"; return 0; }

    # 4. Direct resolution via /proc and /etc/passwd without relying on coreutils.
    # The third whitespace-separated field on the "Uid:" line in /proc/self/status is the EUID.
    if [ -r /proc/self/status ] && [ -r /etc/passwd ]; then
        euid="$(awk '/^Uid:/ {print $3; exit}' /proc/self/status 2>/dev/null)"
        if [ -n "$euid" ]; then
            user="$(awk -F: -v uid="$euid" '$3 == uid {print $1; exit}' /etc/passwd 2>/dev/null)"
            [ -n "$user" ] && { printf '%s\n' "$user"; return 0; }
        fi
    fi

    # 5. Standard environment variables (Bash/POSIX).
    # Fast, but unreliable: unset in cron/systemd and stale after "su" without "-".
    if [ -n "${USER:-}" ]; then
        printf '%s\n' "$USER"
        return 0
    fi
    if [ -n "${LOGNAME:-}" ]; then
        printf '%s\n' "$LOGNAME"
        return 0
    fi

    # 6. Controlling terminal utmp record.
    # Fails in non-interactive shells (containers, CI/CD, cron) and ignores sudo elevation.
    user="$(logname 2>/dev/null)" && [ -n "$user" ] && { printf '%s\n' "$user"; return 0; }

    # 7. Numeric fallback for UIDs without an /etc/passwd entry (common in Kubernetes/OpenShift).
    # Prevents an empty result when the kernel assigns an arbitrary UID to the container.
    euid="${EUID:-$(id -u 2>/dev/null)}"
    if [ -n "$euid" ]; then
        printf '%s\n' "$euid"
        return 0
    fi

    return 1
}

CURRENT_USER="${CURRENT_USER:-$(get_current_user 2>/dev/null || true)}"

# List running processes with full command lines, falling back to direct /proc traversal when ps is absent.
list_processes() {
    if have ps; then
        ps -eo user,pid,stime,args 2>/dev/null && return 0
        ps aux 2>/dev/null && return 0
        ps -ef 2>/dev/null && return 0
    fi

    # Minimal /proc fallback for stripped containers lacking procps or BusyBox ps.
    if [ -d /proc ]; then
        printf '%-12s %7s  %s\n' "USER" "PID" "ARGS"
        local pdir="" pid="" uid="" user="" cmd="" comm=""
        for pdir in /proc/[0-9]*; do
            [ -d "$pdir" ] || continue
            pid="${pdir#/proc/}"

            uid="$(awk '/^Uid:/ {print $3; exit}' "${pdir}/status" 2>/dev/null)"
            user="$uid"
            if [ -n "$uid" ] && [ -r /etc/passwd ]; then
                user="$(awk -F: -v u="$uid" '$3 == u {print $1; exit}' /etc/passwd 2>/dev/null)"
                [ -z "$user" ] && user="$uid"
            fi

            cmd="$(tr '\0' ' ' < "${pdir}/cmdline" 2>/dev/null)"
            if [ -z "$cmd" ] && [ -r "${pdir}/comm" ]; then
                IFS= read -r comm < "${pdir}/comm" 2>/dev/null
                cmd="[${comm}]"
            fi

            printf '%-12s %7s  %s\n' "${user:-?}" "$pid" "${cmd:-?}"
        done
        return 0
    fi

    return 127
}

# List network sockets filtered by state ('listening' or 'established').
# Usage: list_sockets [listening|established]
list_sockets() {
    local mode="${1:-listening}"

    case "$mode" in
        listening|established) ;;
        *) return 2 ;;
    esac

    if [ "$mode" = "established" ]; then
        if have ss; then
            ss -antup state established 2>/dev/null
            return $?
        elif have netstat; then
            netstat -antup 2>/dev/null | awk 'NR <= 2 || $0 ~ /ESTABLISHED/'
            return 0
        elif have lsof; then
            lsof -i -n -P 2>/dev/null | awk 'NR == 1 || $0 ~ /\(ESTABLISHED\)/'
            return 0
        fi
    else
        if have ss; then
            ss -tunlp 2>/dev/null
            return $?
        elif have netstat; then
            netstat -tunlp 2>/dev/null
            return $?
        elif have lsof; then
            lsof -i -n -P 2>/dev/null | awk 'NR == 1 || $0 ~ /\(LISTEN\)/'
            return 0
        fi
    fi

    return 127
}
