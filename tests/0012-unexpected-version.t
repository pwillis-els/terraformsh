#!/usr/bin/env sh
# shellcheck disable=SC2034,SC2154 # Variables are supplied/consumed by test.sh.
# vim: syntax=sh
[ "${DEBUG:-0}" = "1" ] && set -x
set -u

# Run 'terraformsh -D validate' with a fake terraform, which always prints $1.
# Other arguments are environment variables for terraformsh.
_run_with_version () {
    printf '#!/bin/sh\necho "%s"\n' "$1" > "$tmp/fake-terraform"
    chmod +x "$tmp/fake-terraform"
    shift
    cd "$tmp" || return 1
    output="$(env TERRAFORM="$tmp/fake-terraform" "$@" "$testsh_pwd/terraformsh" -D validate 2>&1)"
    status=$?
}

_expect_version_error () {
    if [ "$status" -eq 0 ]; then
        echo "$base_name: ERROR: terraformsh continued with an unexpected version"
        echo "$output"
        return 1
    fi
    if ! printf '%s\n' "$output" | grep -F -- "--version' failed?" >/dev/null; then
        echo "$base_name: ERROR: terraformsh returned $status without a message about the version"
        echo "$output"
        return 1
    fi
}

_t_unexpected_version_shows_error () {
    _run_with_version "Something else 1.2.3"
    _expect_version_error
}

_t_non_numeric_version_shows_error () {
    _run_with_version "Terraform v0.x.1"
    _expect_version_error || return 1
    _run_with_version "Terraform v0.1x.1"
    _expect_version_error
}

# When these variables are set, the version is first read by 'validate'
_t_validate_stops_on_unexpected_version () {
    _run_with_version "Something else 1.2.3" TERRAFORM_NICE_NAME=Terraform TERRAFORM_SHORT_NAME=terraform
    _expect_version_error
}

ext_tests="unexpected_version_shows_error non_numeric_version_shows_error validate_stops_on_unexpected_version"
