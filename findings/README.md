# terraformsh findings

Possible bugs and improvements found in the `terraformsh` script. There is one file per finding, with the code involved, how to reproduce it and a suggested fix.

All findings were checked again on 30 December 2026 against `main` at commit `0c91747`. Each file has a section with the result. The original text in the files refers to commit `d0a01c3`, so line numbers may have changed.

## Fixed

| # | Severity | Finding | Status |
|---|---|---|---|
| [01](01-mktemp-optind-not-reset.md) | Medium-Low | `state rm` wrote its state backup to the temp directory instead of the module directory | Fixed in [#52](https://github.com/pwillis-els/terraformsh/pull/52) |
| [09](09-rfindfiles-unquoted-glob-wordsplit.md) | Medium | Parent config files were ignored when the path contained a space | Fixed in [#51](https://github.com/pwillis-els/terraformsh/pull/51) |

## Confirmed bugs

In the suggested order. Each fix gets its own pull request, with a test that fails before the fix.

| # | Severity | Finding | Status |
|---|---|---|---|
| [11](11-mktemp-infinite-loop-unwritable-dir.md) | Medium-Low | `state rm` hangs forever when the backup file cannot be created | Confirmed, PR in preparation |
| [02](02-apply-errored-tfstate-recovery-dead-code.md) | High | After a failed `apply`, `errored.tfstate` is never pushed. An old `errored.tfstate` makes a successful `apply` return 1 | Confirmed |
| [05](05-process-cmds-subcommand-split.md) | Medium-High | An argument that is also a command name runs as a second command, so `output apply` runs a real `apply` | Confirmed |
| [04](04-version-banner-parse-aborts-silently.md) | Medium | terraformsh exits without any message when it does not recognize the output of `terraform --version` | Confirmed |
| [06](06-validate-version-gate-swallows-and-crashes.md) | Low | `validate` prints a Bash error when the minor version is not a number | Confirmed, fix together with 04 |
| [17](17-aws-bootstrap-value-parsing-fragile.md) | Medium-Low | `aws_bootstrap` misreads valid backend files | Confirmed, one example was wrong |
| [10](10-aws-bootstrap-double-backend-config.md) | Low | `aws_bootstrap` passes every `-backend-config` twice to the last `init` | Confirmed |
| [03](03-already-ran-cmd-init-never-reset.md) | Medium | `init` runs only once per invocation, even after `clean` or when requested explicitly with options | Confirmed, less impact than first written |
| [13](13-rfindfiles-skips-first-level-dirs.md) | Low | Config files placed directly in a first-level directory such as `/opt` are ignored | Confirmed |
| [07](07-approve-read-aborts-on-eof.md) | Low | `approve` without a terminal exits without showing the rejection message | Confirmed |

Small fixes that belong together can share a pull request: 04 with 06, and 17 with 10.

## Needs a decision first

The behavior is confirmed, but the right fix depends on what the maintainer wants.

| # | Severity | Finding | Status |
|---|---|---|---|
| [16](16-implicit-code-execution-from-cwd.md) | Security (High) | Config files in the current directory run as Bash code automatically | Confirmed, needs a decision |
| [12](12-empty-array-set-u-old-bash.md) | High (portability) | Most commands fail on Bash 4.3 and older, while the README says Bash v3+ | Confirmed, needs a decision |
| [08](08-shell-negated-ret-mask.md) | Low | `shell` always reads the setup failure as 0, and the value is never used | Confirmed, needs a decision |

## Optional cleanup

These do not cause wrong behavior today.

| # | Severity | Finding | Status |
|---|---|---|---|
| [20](20-version-spawned-repeatedly.md) | Cleanup | `terraform --version` runs twice and is parsed in two places | Not a bug, can be done with 04 |
| [21](21-eval-constructed-array.md) | Cleanup | Commands are stored as Bash code and run with `eval` | Not a bug |
| [18](18-duplicated-cmd-functions.md) | Cleanup | Many `_cmd_*` functions are nearly identical | Not a bug |
| [14](14-readlinkf-global-variable-leak.md) | Informational | `_readlinkf` sets global variables | No current impact |
| [15](15-use-planfile-default-mismatch.md) | Informational | `USE_PLANFILE` has different default values in different places | No current impact |

## Rejected

| # | Severity | Finding | Status |
|---|---|---|---|
| [19](19-tool-cascade-duplicated.md) | None | The tool selection is repeated, with file lists in opposite orders | Rejected |
| [22](22-aws-bootstrap-altitude.md) | None | `aws_bootstrap` is specific to AWS | Rejected |
