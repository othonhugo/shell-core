<div align="center">

# shell-core

**Write Bash once. Run it everywhere<br><em>(without praying `curl`, `stat`, or `ps` survived the container diet).</em>**

[![Bash](https://img.shields.io/badge/Bash-4.0%2B-4EAA25?style=flat-square&logo=gnubash&logoColor=white)](#requirements)
[![Dependencies](https://img.shields.io/badge/Dependencies-Zero-0A7EA4?style=flat-square)](#overview)
[![Targets](https://img.shields.io/badge/Targets-GNU%20%7C%20BSD-555555?style=flat-square)](#why-shell-core)
[![License](https://img.shields.io/badge/License-MIT-blue?style=flat-square)](./LICENSE)

[Overview](#overview) • [Why shell-core?](#why-shell-core) • [Modules](#modules) • [Quick Start](#quick-start) • [Command Line](#dynamic-help-cli) • [Examples](#examples)

</div>

## Overview

shell-core isolates shell scripts from environment inconsistencies—such as missing GNU coreutils, BSD vs. GNU flag differences, stripped containers, or restricted `PATH` configurations—by wrapping common operations behind consistent, multi-tier fallback interfaces.

## Why shell-core?

Every Bash script starts out happy on your laptop. Then it meets production:

```text
# On your Ubuntu workstation:
$ ./deploy.sh
[OK] Everything works!

# On a teammate's macOS:
stat: illegal option -- c
base64: invalid option -- 'd'

# On an Alpine CI runner:
curl: command not found
column: command not found

# Inside a stripped-down Kubernetes pod:
whoami: not found
ps: not found
```

Suddenly your 20-line helper script has 90 lines of `if command -v curl; then ... elif command -v wget; then ...` copy-pasted across three repositories, and you are debugging GNU vs. BSD flags at 2 AM.

**shell-core ends the Bash portability tax.** It is a modular, zero-dependency standard library that acts as an **Anti-Corruption Layer (ACL)** between your scripts and whatever half-empty toolbox the host happens to ship.

Call one consistent function — `fetch_url`, `hash_value`, `get_current_user`, `archive_dir`, `list_processes` — and shell-core silently cascades through available runtimes (`curl` → `wget` → `python3`, `ss` → `netstat` → `lsof`, `ps` → `/proc`, `column` → pure `awk`) to give you the same predictable behavior everywhere.

## Design Principles

- **Single Responsibility (SRP):** Each module focuses on one operational domain (`encoding`, `archive`, `storage`, `network`, etc.).
- **Load-Order Independent:** Every module includes load guards and avoids hardcoded entrypoint assumptions, supporting both dynamic loading and isolated sourcing.
- **Automatic Multi-Tier Fallbacks:** Functions degrade gracefully across GNU, BSD, BusyBox, `awk`, `/proc`, `openssl`, `python3`, and `perl`.
- **Safe Defaults:** Built-in safeguards against Tar Slip path traversal, catastrophic `rm` targets (`/`, `.`, `..`), partial download artifacts, and shell injection.

## Modules

| Module                        | Responsibility                      | Public Utilities                                                     |
| :---------------------------- | :---------------------------------- | :------------------------------------------------------------------- |
| [`core`](lib/core.sh)         | Capability discovery & base I/O     | `have`, `err`                                                        |
| [`encoding`](lib/encoding.sh) | Base64 & cryptographic digests      | `encode_b64`, `decode_b64`, `hash_value`                             |
| [`archive`](lib/archive.sh)   | Gzip streams & tar archiving        | `compress_gzip`, `decompress_gzip`, `archive_dir`, `extract_archive` |
| [`storage`](lib/storage.sh)   | Ephemeral workspaces & cleanup      | `mktemp_dir`, `store_file`, `remove_file`                            |
| [`exec`](lib/exec.sh)         | Shell & binary invocation           | `execute_source`, `execute_binary`                                   |
| [`network`](lib/network.sh)   | HTTP transfer, TCP probing & subnet | `fetch_url`, `probe_tcp`, `get_local_subnet`                         |
| [`system`](lib/system.sh)     | Identity, processes & sockets       | `get_current_user`, `list_processes`, `list_sockets`                 |
| [`fs`](lib/fs.sh)             | Safe traversal & permissions        | `run_safe_find`, `list_perms`, `format_perms`                        |
| [`format`](lib/format.sh)     | Column alignment & headers          | `column` , `label`                                                   |

## Usage

### Quick Start

Choose the loading strategy that best fits your script or workflow:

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

### Command Line

When initialized via `shell-core.sh` (or invoked directly as `./shell-core.sh`), `shell-core` parses module comments at runtime to provide live documentation:

```bash
shell-core list                # List all public functions and variables grouped by module
shell-core list network        # List symbols in a specific module
shell-core help fetch_url      # Show usage and description for a function (shortcut: `shell-core fetch_url`)
shell-core search gzip         # Search symbol names and descriptions
```

## Examples

Every public utility includes a standalone, runnable script under `examples/<module>/<utility>.sh`:

```bash
# Run any example directly
bash examples/encoding/hash_value.sh
bash examples/fs/format_perms.sh
bash examples/archive/extract_archive.sh
```

### Examples Directory

| Module     | Runnable Examples                                                                                                                                                                                                                      |
| :--------- | :------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------- |
| `core`     | [`have.sh`](examples/core/have.sh), [`err.sh`](examples/core/err.sh)                                                                                                                                                                   |
| `encoding` | [`encode_b64.sh`](examples/encoding/encode_b64.sh), [`decode_b64.sh`](examples/encoding/decode_b64.sh), [`hash_value.sh`](examples/encoding/hash_value.sh)                                                                             |
| `archive`  | [`compress_gzip.sh`](examples/archive/compress_gzip.sh), [`decompress_gzip.sh`](examples/archive/decompress_gzip.sh), [`archive_dir.sh`](examples/archive/archive_dir.sh), [`extract_archive.sh`](examples/archive/extract_archive.sh) |
| `storage`  | [`mktemp_dir.sh`](examples/storage/mktemp_dir.sh), [`store_file.sh`](examples/storage/store_file.sh), [`remove_file.sh`](examples/storage/remove_file.sh)                                                                              |
| `exec`     | [`execute_source.sh`](examples/exec/execute_source.sh), [`execute_binary.sh`](examples/exec/execute_binary.sh)                                                                                                                         |
| `network`  | [`fetch_url.sh`](examples/network/fetch_url.sh), [`probe_tcp.sh`](examples/network/probe_tcp.sh), [`get_local_subnet.sh`](examples/network/get_local_subnet.sh)                                                                        |
| `system`   | [`get_current_user.sh`](examples/system/get_current_user.sh), [`list_processes.sh`](examples/system/list_processes.sh), [`list_sockets.sh`](examples/system/list_sockets.sh)                                                           |
| `fs`       | [`run_safe_find.sh`](examples/fs/run_safe_find.sh), [`list_perms.sh`](examples/fs/list_perms.sh), [`format_perms.sh`](examples/fs/format_perms.sh)                                                                                     |
| `format`   | [`column.sh`](examples/format/column.sh), [`label.sh`](examples/format/label.sh)                                                                                                                                                       |

### Debugging

Internal helper errors are silenced by default. Enable diagnostic messages on `stderr` by setting:

```bash
ACL_DEBUG=1
```

## Requirements

- Bash 4.0+
- No hard external binary dependencies; features degrade gracefully using available POSIX utilities, `awk`, `/proc`, `openssl`, `python3`, or `perl`.
