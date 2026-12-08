#!/usr/bin/env bash
# Stream compression (gzip) and directory archiving/extraction wrappers.

[ -n "${_ACL_ARCHIVE_LOADED:-}" ] && return 0
_ACL_ARCHIVE_LOADED=1

# Internal gzip stream compressor returning 127 when no backend is available.
_compress_gzip_stream() {
    if have gzip; then
        gzip -c 2>/dev/null
    elif have python3; then
        python3 -c '
import gzip, shutil, sys
with gzip.GzipFile(fileobj=sys.stdout.buffer, mode="wb") as gz:
    shutil.copyfileobj(sys.stdin.buffer, gz)
' 2>/dev/null
    elif have perl; then
        perl -e 'use IO::Compress::Gzip qw(gzip); gzip "-", "-" or die;' 2>/dev/null
    else
        return 127
    fi
}

# Internal gzip stream decompressor returning 127 when no backend is available.
_decompress_gzip_stream() {
    if have gzip; then
        gzip -dc 2>/dev/null
    elif have python3; then
        python3 -c '
import gzip, shutil, sys
with gzip.GzipFile(fileobj=sys.stdin.buffer, mode="rb") as gz:
    shutil.copyfileobj(gz, sys.stdout.buffer)
' 2>/dev/null
    elif have perl; then
        perl -e 'use IO::Uncompress::Gunzip qw(gunzip); gunzip "-", "-" or die;' 2>/dev/null
    else
        return 127
    fi
}

# Compress input argument or piped stream using gzip format.
# shellcheck disable=SC2120
compress_gzip() {
    (
        set -o pipefail
        _acl_read_input "$@" 2>/dev/null | _compress_gzip_stream
    )
}

# Decompress gzip-compressed input argument or piped stream.
# shellcheck disable=SC2120
decompress_gzip() {
    (
        set -o pipefail
        _acl_read_input "$@" 2>/dev/null | _decompress_gzip_stream
    )
}

# Package a directory into a gzip-compressed tar archive file or stdout stream.
# Usage: archive_dir <source_dir> [target_file]
archive_dir() {
    local dir="${1:-}" target="${2:-}"

    [ -n "$dir" ] && [ -d "$dir" ] || return 1

    if [ -n "$target" ]; then
        local rc=0
        if have tar && have gzip; then
            tar -czf "$target" -C "$dir" . 2>/dev/null || rc=$?
        elif have tar; then
            (
                set -o pipefail
                tar -cf - -C "$dir" . 2>/dev/null | _compress_gzip_stream > "$target"
            ) || rc=$?
        elif have python3; then
            python3 -c '
import sys, tarfile
with tarfile.open(sys.argv[2], "w:gz") as tar:
    tar.add(sys.argv[1], arcname=".")
' "$dir" "$target" 2>/dev/null || rc=$?
        else
            return 127
        fi

        if [ "$rc" -ne 0 ]; then
            rm -f -- "$target" 2>/dev/null
            return "$rc"
        fi
        return 0
    fi

    # Stream archive directly to stdout without buffering the full archive in memory.
    if have tar && have gzip; then
        tar -czf - -C "$dir" . 2>/dev/null
    elif have tar; then
        (
            set -o pipefail
            tar -cf - -C "$dir" . 2>/dev/null | _compress_gzip_stream
        )
    elif have python3; then
        python3 -c '
import sys, tarfile
with tarfile.open(fileobj=sys.stdout.buffer, mode="w|gz") as tar:
    tar.add(sys.argv[1], arcname=".")
' "$dir" 2>/dev/null
    else
        return 127
    fi
}

# Extract a gzip-compressed tar archive from a file path or piped stdin ('-') into dest.
# Includes path-traversal (Tar Slip) protection in the Python fallback.
# Usage: extract_archive <archive_file|-> [dest_dir]
extract_archive() {
    local src="${1:-}" dest="${2:-.}"

    [ -n "$src" ] || return 1
    mkdir -p -- "$dest" 2>/dev/null || return 1

    if [ "$src" = "-" ]; then
        if have tar && have gzip; then
            tar -xzf - -C "$dest" 2>/dev/null
        elif have tar; then
            (
                set -o pipefail
                _decompress_gzip_stream | tar -xf - -C "$dest" 2>/dev/null
            )
        elif have python3; then
            python3 -c '
import os, sys, tarfile
dest = os.path.realpath(sys.argv[1])
with tarfile.open(fileobj=sys.stdin.buffer, mode="r|gz") as tar:
    for member in tar:
        target = os.path.realpath(os.path.join(dest, member.name))
        if target != dest and not target.startswith(dest + os.sep):
            raise ValueError("Unsafe path in archive: " + member.name)
        if member.issym() or member.islnk():
            link_target = os.path.realpath(os.path.join(os.path.dirname(target), member.linkname))
            if link_target != dest and not link_target.startswith(dest + os.sep):
                raise ValueError("Unsafe link in archive: " + member.name)
        tar.extract(member, dest)
' "$dest" 2>/dev/null
        else
            return 127
        fi
    else
        [ -f "$src" ] && [ -r "$src" ] || return 1

        if have tar && have gzip; then
            tar -xzf "$src" -C "$dest" 2>/dev/null
        elif have tar; then
            (
                set -o pipefail
                _decompress_gzip_stream < "$src" | tar -xf - -C "$dest" 2>/dev/null
            )
        elif have python3; then
            python3 -c '
import os, sys, tarfile
dest = os.path.realpath(sys.argv[2])
with tarfile.open(sys.argv[1], "r:gz") as tar:
    for member in tar.getmembers():
        target = os.path.realpath(os.path.join(dest, member.name))
        if target != dest and not target.startswith(dest + os.sep):
            raise ValueError("Unsafe path in archive: " + member.name)
        if member.issym() or member.islnk():
            link_target = os.path.realpath(os.path.join(os.path.dirname(target), member.linkname))
            if link_target != dest and not link_target.startswith(dest + os.sep):
                raise ValueError("Unsafe link in archive: " + member.name)
        tar.extract(member, dest)
' "$src" "$dest" 2>/dev/null
        else
            return 127
        fi
    fi
}
