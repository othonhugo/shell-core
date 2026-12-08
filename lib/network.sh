#!/usr/bin/env bash
# Portable HTTP client, TCP reachability probing, and local subnet discovery wrappers.

[ -n "${_ACL_NETWORK_LOADED:-}" ] && return 0
_ACL_NETWORK_LOADED=1

# Fetch remote HTTP/HTTPS content to stdout or a target file.
# Supports repeated -H flags and fails cleanly on HTTP 4xx/5xx errors.
# Usage: fetch_url [-X METHOD] [-H HEADER]... [-t TIMEOUT] <url> [target_file]
fetch_url() {
    local method="GET" timeout="3"
    local -a headers=()

    while [ $# -gt 0 ]; do
        case "$1" in
            -X)
                [ $# -ge 2 ] || return 2
                method="$2"
                shift 2
                ;;
            -H)
                [ $# -ge 2 ] || return 2
                headers+=("$2")
                shift 2
                ;;
            -t)
                [ $# -ge 2 ] || return 2
                timeout="$2"
                shift 2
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

    local url="${1:-}" target="${2:-}"
    [ -n "$url" ] || return 1

    local rc=0
    local hdr=""

    if have curl; then
        local -a curl_args=(-fsSL -X "$method" --max-time "$timeout")
        for hdr in "${headers[@]}"; do
            curl_args+=(-H "$hdr")
        done
        if [ -n "$target" ]; then
            curl_args+=(-o "$target")
        fi
        curl "${curl_args[@]}" -- "$url" 2>/dev/null || rc=$?
    elif have wget; then
        local -a wget_args=(-q "--method=${method}" -T "$timeout")
        for hdr in "${headers[@]}"; do
            wget_args+=("--header=${hdr}")
        done
        if [ -n "$target" ]; then
            wget_args+=(-O "$target")
        else
            wget_args+=(-O-)
        fi
        wget "${wget_args[@]}" -- "$url" 2>/dev/null || rc=$?
    elif have python3; then
        python3 -c '
import shutil, sys, urllib.request
url, target, method, to = sys.argv[1], sys.argv[2], sys.argv[3], float(sys.argv[4])
hdrs = {}
for raw in sys.argv[5:]:
    if ":" in raw:
        k, v = raw.split(":", 1)
        hdrs[k.strip()] = v.strip()
req = urllib.request.Request(url, headers=hdrs, method=method)
with urllib.request.urlopen(req, timeout=to) as resp:
    if target:
        with open(target, "wb") as out:
            shutil.copyfileobj(resp, out)
    else:
        shutil.copyfileobj(resp, sys.stdout.buffer)
' "$url" "$target" "$method" "$timeout" "${headers[@]}" 2>/dev/null || rc=$?
    else
        return 127
    fi

    # Remove partial download artifacts when a file transfer fails.
    if [ "$rc" -ne 0 ] && [ -n "$target" ]; then
        rm -f -- "$target" 2>/dev/null
    fi

    return "$rc"
}

# Probe TCP port reachability on a target host with strict input validation.
# Usage: probe_tcp <host> <port> [timeout_seconds]
probe_tcp() {
    local host="${1:-}" port="${2:-}" timeout="${3:-1}"

    [ -n "$host" ] || return 2
    case "$port" in
        ''|*[!0-9]*) return 2 ;;
    esac
    if [ "$port" -lt 1 ] || [ "$port" -gt 65535 ]; then
        return 2
    fi
    case "$timeout" in
        ''|*[!0-9.]*) return 2 ;;
    esac

    if have nc; then
        nc -z -w "$timeout" -- "$host" "$port" >/dev/null 2>&1 && return 0
        nc -z -w "$timeout" "$host" "$port" >/dev/null 2>&1 && return 0
    fi

    # Pass host and port as positional parameters to eliminate shell injection in /dev/tcp.
    if have timeout; then
        timeout "$timeout" bash -c 'exec 3<>"/dev/tcp/$1/$2" && exec 3<&- 3>&-' _ "$host" "$port" >/dev/null 2>&1 && return 0
    fi

    if have python3; then
        python3 -c '
import socket, sys
with socket.create_connection((sys.argv[1], int(sys.argv[2])), timeout=float(sys.argv[3])):
    pass
' "$host" "$port" "$timeout" >/dev/null 2>&1 && return 0
    fi

    if have perl; then
        perl -MIO::Socket::INET -e '
my $s = IO::Socket::INET->new(PeerHost => $ARGV[0], PeerPort => $ARGV[1], Proto => "tcp", Timeout => $ARGV[2]) or exit 1;
close $s;
' "$host" "$port" "$timeout" >/dev/null 2>&1 && return 0
    fi

    if have curl; then
        curl -s --connect-timeout "$timeout" --max-time "$timeout" "http://${host}:${port}" >/dev/null 2>&1 && return 0
    fi

    return 1
}

# Resolve the primary local IPv4 /24 subnet prefix (e.g., 192.168.1).
get_local_subnet() {
    local ip=""

    # Prefer routing table lookup to identify the true default egress IP on multi-homed hosts.
    if have ip; then
        ip="$(ip -4 route get 1.1.1.1 2>/dev/null | awk '{for (i=1; i<=NF; i++) if ($i == "src") {print $(i+1); exit}}')"
        if [ -z "$ip" ]; then
            ip="$(ip -o -4 addr show scope global 2>/dev/null | awk '{split($4, a, "/"); print a[1]; exit}')"
        fi
    fi

    if [ -z "$ip" ] && have ifconfig; then
        ip="$(ifconfig 2>/dev/null | awk '/inet / && $2 !~ /^127\./ {sub(/^addr:/, "", $2); print $2; exit}')"
    fi

    if [ -z "$ip" ] && have hostname; then
        ip="$(hostname -I 2>/dev/null | awk '{for (i=1; i<=NF; i++) if ($i ~ /^[0-9]+\.[0-9]+\.[0-9]+\.[0-9]+$/ && $i !~ /^127\./) {print $i; exit}}')"
    fi

    if [ -n "$ip" ]; then
        case "$ip" in
            *.*.*.*)
                printf '%s\n' "${ip%.*}"
                return 0
                ;;
        esac
    fi

    return 1
}
