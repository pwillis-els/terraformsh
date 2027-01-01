# Creating a file only when the name is free: `set -C` versus `touch`

Gathered: 2026-12-31.

## Question

`_mktemp` in [`terraformsh`](../../terraformsh) must create a file (or a
directory) whose name is not in use, and must never return a name that
already exists or follow a name that another process created.  This note
records how the shell's `noclobber` option (`set -C`) and the `touch`
utility behave for each failure mode, across operating systems and shell
versions.  See [ADR-0001](../adrs/0001-create-only-temp-file-creation.md)
for the decision that uses these findings.

## Summary

- `set -C` with `>` is the operation POSIX defines for atomic create-only
  file creation.  POSIX names unique temporary files as its purpose.
- Bash has used the same `noclobber_open()` logic in every version checked
  (2.05b, 3.0, 3.2, 5.3).  macOS `/bin/bash` is 3.2.57, so macOS and Linux
  Bash behave the same.
- For an existing regular file, a symlink to a regular file, a broken
  symlink, a symlink loop or a directory, all shells tested fail the
  redirection.
- POSIX does not require failure for non-regular files.  In all shells
  tested a device node is opened (success) and a FIFO blocks forever.
  `_mktemp`'s pre-check (`[ -e ] || [ -L ]`) stops these when they already
  exist; only a concurrent creator can expose them.
- `touch` cannot detect a collision at all, on any platform: it returns 0
  for an existing file or directory, and it follows symlinks.

## POSIX rules

POSIX.1-2024, XCU section 2.7.2 "Redirecting Output"
([live](https://pubs.opengroup.org/onlinepubs/9799919799/utilities/V3_chap02.html#tag_19_07_02) ·
[offline excerpt](../offline/posix-xcu-2.7.2-redirecting-output.md)):

> Output redirection using the `'>'` format shall fail if the noclobber
> option is set ... and the file named by the expansion of word exists and
> is either a regular file or a symbolic link that resolves to a regular
> file; it may also fail if the file is a symbolic link that does not
> resolve to an existing file.  The check for existence, file creation,
> and open operations shall be performed atomically as is done by the
> `open()` function ... when the `O_CREAT` and `O_EXCL` flags are set ...
> Performing these operations atomically ensures that the creation of lock
> files and unique (often temporary) files is reliable.

Points that matter for `_mktemp`:

- Atomic check-and-create with `O_CREAT|O_EXCL` is required for regular
  files.  This is the create-only operation we need.
- A broken symlink "may fail", not "shall fail".  A conforming shell is
  allowed to follow it and create the target.
- Non-regular files (FIFO, device, socket) are outside the required
  failure set, so each shell decides.

`set -C` is in every shell ported from the Bourne shell, including `dash`,
`ksh`, `zsh`, `busybox ash`, `mksh` and Bash.  POSIX also defines `>|` to
override `noclobber` for one redirection.

## Bash source, by version

The function that implements `set -C` is `noclobber_open()` in `redir.c`.
Sources were downloaded from <https://ftp.gnu.org/gnu/bash/> on 2026-12-31
and the function compared with `awk '/^noclobber_open/,/^}/'`:

| Release | Result |
|---|---|
| 2.05b (2001) | identical text |
| 3.0 | identical text |
| 3.2 (macOS ships 3.2.57) | identical text |
| 5.3 | same logic; only signature changed to `const char *filename` |

Excerpts: [bash `noclobber_open()` 3.2 and 5.3](../offline/bash-noclobber-open.md).

The logic:

1. `stat(name)`.  If it succeeds and the target is a regular file → fail
   with `NOCLOBBER_REDIRECT`.
2. If `stat` failed (name missing, broken symlink, symlink loop) →
   `open(name, flags|O_EXCL)`.  `O_EXCL` fails with `EEXIST` for any
   existing directory entry, including a broken symlink.  This is the
   atomic step.
3. If `stat` succeeded but the type is not regular (FIFO, device,
   directory) → `open()` without `O_EXCL` and without `O_TRUNC`, then a
   `fstat()` check that the opened file is still the same non-regular one.
4. POSIX mode does not change this path.

## Observed behaviour

Command: `<shell> -c 'set -C; : > "$1"' _ NAME`, run on Linux
(kernel `x86_64`), 2026-12-31.  Shells: GNU bash 5.3.9, dash 0.5.12,
BusyBox v1.37.0 `sh`, mksh R59c.

| Existing name | bash | dash | busybox sh | mksh |
|---|---|---|---|---|
| regular file | fail | fail | fail | fail |
| symlink to regular file | fail | fail | fail | fail |
| **broken symlink** | **fail** | **fail** | **fail** | **fail** |
| symlink loop | fail | fail | fail | fail |
| directory | fail (`Is a directory`) | fail | fail | fail |
| `/dev/null` (char device) | **success** | **success** | **success** | **success** |
| FIFO | **blocks** (timeout) | **blocks** | **blocks** | **blocks** |

Error text differs by shell (`cannot overwrite existing file`,
`cannot create ... File exists`, `can't create ... File exists`), so code
must use the exit status, not the message.

Bash 3.2 (macOS) was not run, but its source is identical to the versions
that were run (see above).

## `touch` behaviour

Observed on the same machine (GNU coreutils replaced by uutils coreutils
0.10.0; `man touch`), plus POSIX and GNU/BSD documentation:

| Existing name | Result |
|---|---|
| regular file | **exit 0**, updates timestamps |
| directory | **exit 0**, updates directory timestamps |
| symlink to file or directory | **exit 0**, follows the link |
| broken symlink, target parent writable | **exit 0**, creates the target file |
| missing parent | exit 1, `No such file or directory` |
| read-only / unwritable parent | exit 1, `Permission denied` / `Read-only file system` |
| parent not searchable | exit 1, `Permission denied` |

`touch` has no create-only mode.  POSIX has no `-h` for it either, so it
follows symlinks everywhere.  The behaviour is the same on GNU, BSD, macOS
and uutils.

## Consequences for `_mktemp`

- Files are created with `( set -C ; : > "$_new" )`; directories with
  `mkdir`.  `set -C` runs in a subshell, so it does not affect the rest of
  the script.
- The name is tested with `[ -e "$_new" ] || [ -L "$_new" ]` before the
  attempt, which catches every existing type including a broken symlink.
  That makes the non-regular cases (device, FIFO) reachable only when
  another process creates the name between the test and the redirection.
- A concurrent device node at that name makes the redirection succeed;
  `:` writes zero bytes, but the name is not ours.  A concurrent FIFO
  makes the redirection block.
- A concurrent broken symlink is safe on Bash (step 2 above) but POSIX
  allows another shell to follow it.  `terraformsh` is Bash-only, so this
  does not affect it.
- Permissions are the same as `touch`: mode 0666 minus umask.
- `O_EXCL` is not reliable on NFSv2; NFSv3 and later are fine.

## Zero non-regular-file risk (not implemented)

A lock directory removes the non-regular-file race: `mkdir "$_new.lock"`
fails for every existing type in every shell and OS, then create the file
inside that private name and `rmdir` the lock.  Cost: extra syscalls and
cleanup on every error path.  This is undecided; see
[ADR-0001](../adrs/0001-create-only-temp-file-creation.md).

## Sources

Retrieved 2026-12-31.

- POSIX.1-2024 XCU 2.7.2 Redirecting Output:
  <https://pubs.opengroup.org/onlinepubs/9799919799/utilities/V3_chap02.html#tag_19_07_02>
  · [offline excerpt](../offline/posix-xcu-2.7.2-redirecting-output.md)
- Bash sources (`redir.c`, `CHANGES`): <https://ftp.gnu.org/gnu/bash/>
  (archives `bash-2.05b.tar.gz`, `bash-3.0.tar.gz`, `bash-3.2.tar.gz`,
  `bash-5.3.tar.gz`) · [offline excerpt](../offline/bash-noclobber-open.md)
- Local `man 1 touch`, `man 1 mkdir` (uutils coreutils 0.10.0)
- Local experiments: bash 5.3.9, dash 0.5.12, BusyBox v1.37.0, mksh R59c
