# `shell-core`

A modular Bash Anti-Corruption Layer (ACL) library providing portable, fallback-driven primitives for scripting across heterogeneous Linux and minimal container environments.

## Overview

`shell-core` isolates shell scripts from environment inconsistencies—such as missing GNU coreutils, BSD vs. GNU flag differences, stripped containers, or restricted `PATH` configurations—by wrapping common operations behind consistent, multi-tier fallback interfaces.

### Design Principles

- **Single Responsibility (SRP):** Each module focuses on a distinct operational domain (`encoding`, `archive`, `storage`, `network`, etc.).
- **Load-Order Independent:** Modules include load guards and avoid hardcoded entrypoint dependencies, making them ready for dynamic loading or isolated sourcing.
- **Graceful Fallbacks:** Functions automatically cascade across available system runtimes (e.g., `curl` → `wget` → `python3`, or `ss` → `netstat` → `lsof`, or `ps` → `/proc`).
- **Safe Defaults:** Built-in protections against path traversal, catastrophic `rm` targets, partial artifacts, and shell injection.

## Modules

| Module              | Responsibility                      | Public Functions                                                     |
| :------------------ | :---------------------------------- | :------------------------------------------------------------------- |
| `lib/core.sh`       | Capability discovery & base I/O     | `have`, `err`                                                        |
| `lib/encoding.sh`   | Base64 & cryptographic digests      | `encode_b64`, `decode_b64`, `hash_value`                             |
| `lib/archive.sh`    | Gzip streams & tar archiving        | `compress_gzip`, `decompress_gzip`, `archive_dir`, `extract_archive` |
| `lib/storage.sh`    | Ephemeral workspaces & cleanup      | `mktemp_dir`, `store_file`, `remove_file`                            |
| `lib/exec.sh`       | Shell & binary invocation           | `execute_source`, `execute_binary`                                   |
| `lib/network.sh`    | HTTP transfer, TCP probing & subnet | `fetch_url`, `probe_tcp`, `get_local_subnet`                         |
| `lib/system.sh`     | Identity, processes & sockets       | `get_current_user`, `list_processes`, `list_sockets`                 |
| `lib/filesystem.sh` | Safe traversal & permissions        | `run_safe_find`, `list_perms`, `format_perms`                        |
| `lib/format.sh`     | Column alignment & headers          | `column` (polyfill), `label`                                         |

## Usage

### Loading Modules

Choose the loading strategy that best fits your script or framework:

```bash
# 1. Recommended: load all modules via the entrypoint (also exposes the `shell-core` help CLI)
source ./shell-core.sh

# 2. Dynamic loading: source every module directly without the entrypoint
for mod in ./lib/*.sh; do
    [ -f "$mod" ] && source "$mod"
done

# 3. Selective loading: source only `core.sh` plus the specific modules you need
source ./lib/core.sh
source ./lib/encoding.sh
source ./lib/network.sh
```

> **Tip:** Every module has an include guard, so sourcing the same file multiple times in a session is a safe no-op.

### Dynamic Help CLI

When initialized via `shell-core.sh` (or invoked directly as `./shell-core.sh`), `shell-core` inspects module comments at runtime to provide live documentation:

```bash
shell-core list                # List all public functions and variables grouped by module
shell-core list network        # List symbols in a specific module
shell-core help fetch_url      # Show usage and description for a function (shortcut: `shell-core fetch_url`)
shell-core search gzip         # Search symbol names and descriptions
```

### Examples

#### Identity & Safe Filesystem Inspection

```bash
# Resolve the current effective user even without coreutils or /etc/passwd entries
printf 'Running as: %s\n' "$(get_current_user)"

# Find config files while automatically pruning /proc, /sys, /dev, /run, and /snap,
# then format permissions into an aligned table with a conditional section header
run_safe_find /etc -name '*.conf' \
    | format_perms \
    | column -t -s ';' \
    | label "Config Files"
```

#### Encoding & Cryptographic Hashing

```bash
# Accepts either a positional argument or piped stdin
encoded="$(encode_b64 "hello world")"
printf '%s' "$encoded" | decode_b64

# Compute digests across GNU coreutils, shasum, OpenSSL, or Python
hash_value -a sha256 "hello world"
printf 'hello world' | hash_value -a md5
```

#### Networking & Reachability Probing

```bash
# Fetch remote content with custom headers and timeout (supports repeated -H flags)
fetch_url \
    -H "Accept: application/json" \
    -H "User-Agent: shell-core" \
    -t 5 \
    "https://api.example.com/status"

# Check TCP port connectivity and discover the primary local /24 subnet
if probe_tcp 127.0.0.1 8080 2; then
    printf 'Local service is reachable on subnet %s.0/24\n' "$(get_local_subnet)"
fi
```

#### Ephemeral Workspaces & Streaming Archives

```bash
# Create an isolated 0700 workspace, stream-archive a directory into it, and clean up safely
workdir="$(mktemp_dir "backup")"
archive_dir /etc/nginx | extract_archive "-" "$workdir"
remove_file "$workdir"
```

### Debugging

Internal helper errors are silenced by default. Enable diagnostic messages on `stderr` by setting:

```bash
ACL_DEBUG=1
```

## Requirements

- **Bash 4.0+**
- No hard external binary dependencies; features degrade gracefully using available POSIX utilities, `awk`, `/proc`, `openssl`, `python3`, or `perl`.
