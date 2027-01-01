# ADR-0001: Create temporary files atomically with `set -C`, not `touch`

## Status

Accepted.

## Date

2026-12-31.

## Context

`_mktemp` in [`terraformsh`](../../terraformsh) makes a new file (or
directory with `-d`) whose name is not in use, and prints the path.  The
caller passes the path to `terraform state rm -backup=...`, so the name must
be new and must belong to terraformsh.

The original code:

```sh
[ -e "$_new" ] && continue
"$_cmd" "$_new" && break
[ -e "$_new" ] || return 1 # not a name collision, so retrying will not help
```

Problems found:

1. `touch` (used for files) is not a create-only operation.  On every OS
   and coreutils variant it returns 0 and updates timestamps when the name
   exists, and it follows symlinks.  A name collision could therefore make
   `_mktemp` return a file that belongs to someone else, and a broken
   symlink could make it create a file somewhere else.
2. `[ -e ]` follows symlinks, so it cannot see a broken symlink.  A real
   collision was reported as "not a name collision, so retrying will not
   help", and the function returned 1.
3. The loop counter check sat after the `continue` path, so a run of taken
   names could loop without ever hitting the 100-try limit.

`mkdir` (used for `-d`) already fails for any existing name and does not
follow symlinks, so only the file case was unsafe.  Details and sources are
in the research note
[Create-only files with noclobber](../research/create-only-files-with-noclobber.md).

## Decision

- Create files with `( set -C ; : > "$_new" )`.  POSIX defines `>` with
  `noclobber` set as an atomic check-and-create (`O_CREAT|O_EXCL`) that
  fails for an existing regular file or a symlink to one.  Bash implements
  the same `noclobber_open()` logic in 2.05b, 3.0, 3.2 and 5.3, so macOS
  Bash 3.2 and Linux Bash 5.x behave the same.  `set -C` is set in a
  subshell, so it does not affect the rest of the script.
- Keep `mkdir` for directories.
- Treat a name as taken when `[ -e "$_new" ] || [ -L "$_new" ]` is true,
  both before the attempt and after a failed attempt.  `-L` catches a
  broken symlink.
- Check the loop counter at the top of every try, so every retry path is
  bounded.
- Log the real error with `_stderrlog` and return 1 when creation failed and
  the name is still free.  `_log` is not used because it writes to stdout,
  which would corrupt the path that `_mktemp` prints.
- Update [`tests/0010-mktemp-failure.t`](../../tests/0010-mktemp-failure.t):
  it stubbed `touch` to fail, which the code no longer calls.  It now makes
  creation fail by running in `/proc` (no new files, even for root, which is
  how CI runs) or a read-only directory.

## Alternatives Considered

### Keep `touch`
- Rejected: `touch` returns 0 for existing files and directories and
  follows symlinks on every platform.  It cannot detect a collision.

### Test the name with `[ -e ]`, then `touch`
- Rejected: the test and the create are not atomic, and a symlink created in
  between is followed by `touch`.  Also `touch` still hides an existing
  name that appears in the gap.

### Use the system `mktemp`
- Rejected: macOS `mktemp` does not support `-p` and needs a template that
  ends in `X`; the caller's template is `backup.XXXXXXXXXX.tfstate`.
  Replacing the template rules would change the function's interface.

### `mkdir` lock, then create the file inside it
- Not rejected on correctness, only deferred.  See below.

## Consequences

- `_mktemp` never returns an existing regular file, a symlink to one, a
  broken symlink or a directory, and it never follows a symlink on Bash.
- Positives from the fix: a collision no longer returns 1 with the wrong
  reason, and the retry loop cannot run forever.
- Caveat: POSIX does not require `set -C` to fail for non-regular files.
  Tested shells (bash, dash, busybox sh, mksh) open a device node
  successfully and block on a FIFO.  `_mktemp`'s pre-check catches a device
  or FIFO that already exists; only another process creating the exact
  random name in the gap can reach these cases.
- Caveat: `O_EXCL` is not reliable on NFSv2.  NFSv3 and later are fine.
- Permissions are unchanged: mode 0666 minus umask, same as `touch`.
- Error text from the redirection differs by shell, so callers must use the
  exit status only.

## Undecided: zero non-regular-file risk

A lock directory would remove even the device/FIFO race: `mkdir
"$_new.lock"` fails for every existing name type in every shell and OS,
then create the file inside it and `rmdir` the lock.  This is **undecided**
and may be implemented in the future if the race matters.  It was not done
now because it adds syscalls and cleanup on every error path for a window
that needs a concurrent creator to guess a random name.
