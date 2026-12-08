#!/usr/bin/env bash
# Cross-platform Base64 encoding/decoding and cryptographic digest wrappers.

[ -n "${_ACL_ENCODING_LOADED:-}" ] && return 0
_ACL_ENCODING_LOADED=1

# Internal stream encoder returning 127 if no Base64 backend exists.
_encode_b64_stream() {
    if have base64; then
        (
            set -o pipefail
            base64 2>/dev/null | tr -d '\r\n'
        )
    elif have openssl; then
        openssl base64 -A 2>/dev/null
    elif have python3; then
        python3 -c 'import sys, base64; sys.stdout.write(base64.b64encode(sys.stdin.buffer.read()).decode("ascii"))' 2>/dev/null
    elif have perl; then
        perl -MMIME::Base64 -0777 -ne 'print encode_base64($_, "")' 2>/dev/null
    else
        return 127
    fi
}

# Detect the portable Base64 decode flag (-d vs -D) without consuming caller stdin.
_detect_base64_decode_flag() {
    if printf 'QQ==' | base64 -d >/dev/null 2>&1; then
        printf '%s\n' "-d"
        return 0
    elif printf 'QQ==' | base64 -D >/dev/null 2>&1; then
        printf '%s\n' "-D"
        return 0
    fi
    return 1
}

# Internal stream decoder returning 127 if no Base64 backend exists.
_decode_b64_stream() {
    if have base64; then
        local flag=""
        if flag="$(_detect_base64_decode_flag)"; then
            base64 "$flag" 2>/dev/null
            return $?
        fi
    fi

    if have openssl; then
        openssl enc -d -base64 -A 2>/dev/null
    elif have python3; then
        python3 -c 'import sys, base64; sys.stdout.buffer.write(base64.b64decode(sys.stdin.read()))' 2>/dev/null
    elif have perl; then
        perl -MMIME::Base64 -0777 -ne 'print decode_base64($_)' 2>/dev/null
    else
        return 127
    fi
}

# Encode input argument or piped stream into a single-line ASCII Base64 string.
encode_b64() {
    (
        set -o pipefail
        _acl_read_input "$@" 2>/dev/null | _encode_b64_stream
    ) || return $?

    printf '\n'
}

# Decode a Base64 argument or piped stream into raw bytes.
decode_b64() {
    (
        set -o pipefail
        _acl_read_input "$@" 2>/dev/null | _decode_b64_stream
    )
}

# Internal digest stream processor supporting GNU coreutils, shasum, OpenSSL, Python, and BSD md5.
_hash_stream() {
    local algo="$1"

    if have "${algo}sum"; then
        (
            set -o pipefail
            "${algo}sum" 2>/dev/null | awk '{print $1}'
        )
        return $?
    fi

    # Restrict shasum strictly to SHA-family algorithms to prevent silent fallback mismatches.
    if have shasum; then
        local sha_bits=""
        case "$algo" in
            sha1)      sha_bits="1" ;;
            sha224)    sha_bits="224" ;;
            sha256)    sha_bits="256" ;;
            sha384)    sha_bits="384" ;;
            sha512)    sha_bits="512" ;;
            sha512224) sha_bits="512224" ;;
            sha512256) sha_bits="512256" ;;
        esac
        if [ -n "$sha_bits" ]; then
            (
                set -o pipefail
                shasum -a "$sha_bits" 2>/dev/null | awk '{print $1}'
            )
            return $?
        fi
    fi

    if have openssl; then
        (
            set -o pipefail
            openssl dgst "-${algo}" 2>/dev/null | awk '{print $NF}'
        )
        return $?
    fi

    # Pass algorithm via sys.argv rather than string interpolation to avoid Python code injection.
    if have python3; then
        python3 -c '
import hashlib, sys
h = hashlib.new(sys.argv[1])
for chunk in iter(lambda: sys.stdin.buffer.read(65536), b""):
    h.update(chunk)
print(h.hexdigest())
' "$algo" 2>/dev/null
        return $?
    fi

    if [ "$algo" = "md5" ] && have md5; then
        md5 -q 2>/dev/null
        return $?
    fi

    return 127
}

# Calculate the hexadecimal cryptographic digest of an argument or piped stream.
# Usage: hash_value [-a ALGORITHM] [input_string]
hash_value() {
    local algo="sha256"

    while [ $# -gt 0 ]; do
        case "$1" in
            -a)
                [ $# -ge 2 ] || return 2
                algo="$2"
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

    # Normalize algorithm name to lowercase and reject unsafe characters.
    algo="$(printf '%s' "$algo" | tr '[:upper:]' '[:lower:]')"
    case "$algo" in
        ''|*[!a-z0-9_-]*) return 2 ;;
    esac

    (
        set -o pipefail
        _acl_read_input "$@" 2>/dev/null | _hash_stream "$algo"
    )
}
