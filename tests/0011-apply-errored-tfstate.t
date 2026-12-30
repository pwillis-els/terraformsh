#!/usr/bin/env sh
# shellcheck disable=SC2034,SC2154 # Variables are supplied/consumed by test.sh.
# vim: syntax=sh
[ "${DEBUG:-0}" = "1" ] && set -x
set -u

# An 'errored.tfstate' left by an earlier apply must not make a successful one fail
_t_successful_apply_ignores_old_errored_tfstate () {
    mkdir -p "$tmp/module" || return 1
    cat > "$tmp/fake-terraform" <<'EOT'
#!/bin/sh
[ "$1" = "--version" ] && echo "Terraform v1.6.6" && exit 0
echo "$*" >> "$TF_LOG_FILE"
EOT
    chmod +x "$tmp/fake-terraform"
    : > "$tmp/log"
    cd "$tmp/module" || return 1
    echo "old state" > errored.tfstate

    output="$(TERRAFORM="$tmp/fake-terraform" TF_LOG_FILE="$tmp/log" "$testsh_pwd/terraformsh" -D -P apply output 2>&1)"
    status=$?

    if ! grep "^apply" "$tmp/log" >/dev/null; then
        echo "$base_name: ERROR: 'apply' did not run"
        echo "$output"
        return 1
    fi
    if [ "$status" -ne 0 ]; then
        echo "$base_name: ERROR: terraformsh returned $status after a successful apply"
        echo "$output"
        return 1
    fi
    if ! grep "^output" "$tmp/log" >/dev/null; then
        echo "$base_name: ERROR: the command after 'apply' did not run"
        echo "$output"
        return 1
    fi
    if grep "^state push" "$tmp/log" >/dev/null || [ ! "$(cat errored.tfstate)" = "old state" ]; then
        echo "$base_name: ERROR: the old errored.tfstate was pushed, changed or removed"
        echo "$output"
        return 1
    fi
}

ext_tests="successful_apply_ignores_old_errored_tfstate"
