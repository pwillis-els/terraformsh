# Offline excerpt: POSIX.1-2024 XCU 2.7.2 "Redirecting Output"

Source: <https://pubs.opengroup.org/onlinepubs/9799919799/utilities/V3_chap02.html#tag_19_07_02>
Retrieved: 2026-12-31.  Only the parts that mention `noclobber` are copied
here; text is quoted, not rewritten.

## 2.7.2 Redirecting Output

> The two general formats for redirecting output are:
>
> `[n] > word`  
> `[n] >| word`
>
> ...
>
> Output redirection using the `'>'` format shall fail if the noclobber
> option is set (see the description of `set -C`) and the file named by the
> expansion of word exists and is either a regular file or a symbolic link
> that resolves to a regular file; it may also fail if the file is a
> symbolic link that does not resolve to an existing file.  The check for
> existence, file creation, and open operations shall be performed
> atomically as is done by the `open()` function as defined in System
> Interfaces volume of POSIX.1-2024 when the `O_CREAT` and `O_EXCL` flags
> are set, except that if the file exists and is a symbolic link, the open
> operation need not fail with `[EEXIST]` unless the symbolic link resolves
> to an existing regular file.  Performing these operations atomically
> ensures that the creation of lock files and unique (often temporary)
> files is reliable, with important caveats detailed in C.2.7.2 Redirecting
> Output.  The check for the type of the file need not be performed
> atomically with the check for existence, file creation, and open
> operations.  If not, there is a potential race condition that may result
> in a misleading shell diagnostic message when redirection fails.  See
> XRAT C.2.7.2 Redirecting Output for more details.
>
> In all other cases (noclobber not set, redirection using `'>'` does not
> fail for the reasons stated above, or redirection using the `">|"`
> format), output redirection shall cause the file whose name results from
> the expansion of word to be opened for output on the designated file
> descriptor, or standard output if none is specified.  If the file does
> not exist, it shall be created as an empty file; otherwise, it shall be
> opened as if the `open()` function was called with the `O_TRUNC` flag
> set.

## `set -C`

> `-C` (Uppercase C.) Prevent existing regular files from being overwritten
> by the shell's `'>'` redirection operator (see 2.7.2 Redirecting Output);
> the `">|"` redirection operator shall override this noclobber option for
> an individual file.

> `noclobber` — Equivalent to `-C` (uppercase C).
