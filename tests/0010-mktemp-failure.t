#!/usr/bin/env sh
# shellcheck disable=SC2034,SC2154 # Variables are supplied/consumed by test.sh.
# vim: syntax=sh
[ "${DEBUG:-0}" = "1" ] && set -x
set -u

_t_state_rm_stops_when_backup_cannot_be_created () {
    module="$tmp/module"
    mkdir -p "$module" || return 1
    # Make the backup file impossible to create.  A read-only directory does
    # not stop root (which runs the tests in CI), so use /proc, which admits
    # no new files even for root, when it is available; otherwise rely on
    # permissions.
    if [ -d /proc/self ] ; then
        cd /proc/self || return 1
    else
        chmod 500 "$module" || return 1
        cd "$module" || return 1
    fi

    # 'timeout' returns 124 if terraformsh is still running after 10 seconds
    output="$(timeout 10 "$testsh_pwd/terraformsh" -N -D state rm null_resource.example 2>&1)"
    status=$?
    if [ "$status" -eq 124 ]; then
        echo "$base_name: ERROR: 'state rm' hangs when the backup file cannot be created"
        echo "$output"
        return 1
    fi
    if [ "$status" -eq 0 ]; then
        echo "$base_name: ERROR: 'state rm' continued without a backup file"
        echo "$output"
        return 1
    fi

    if ! printf '%s\n' "$output" | grep -F -- "Could not create a state backup file in '" >/dev/null; then
        echo "$base_name: ERROR: no message about the backup file that could not be created"
        echo "$output"
        return 1
    fi
}

# The second removal must not try the backup file name of the first one forever
_t_state_rm_twice_creates_two_backups () {
    mkdir -p "$tmp/twice" || return 1
    cat > "$tmp/fake-terraform" <<'EOT'
#!/bin/sh
[ "$1" = "--version" ] && echo "Terraform v1.6.6" && exit 0
echo "$*" >> "$TF_LOG_FILE"
EOT
    chmod +x "$tmp/fake-terraform"
    : > "$tmp/log"
    cd "$tmp/twice" || return 1

    output="$(TERRAFORM="$tmp/fake-terraform" TF_LOG_FILE="$tmp/log" timeout 10 "$testsh_pwd/terraformsh" -D state rm null_resource.one state rm null_resource.two 2>&1)"
    status=$?
    if [ "$status" -ne 0 ]; then
        echo "$base_name: ERROR: two 'state rm' in one run returned $status (124 means that it hangs)"
        echo "$output"
        return 1
    fi

    removals="$(grep -c "^state rm" "$tmp/log")"
    backups="$(find . -name 'backup.*.tfstate' | wc -l)"
    if [ "$removals" -ne 2 ] || [ "$backups" -ne 2 ]; then
        echo "$base_name: ERROR: expected 2 removals and 2 backup files, got $removals and $backups"
        echo "$output"
        return 1
    fi
}

ext_tests="state_rm_stops_when_backup_cannot_be_created state_rm_twice_creates_two_backups"
