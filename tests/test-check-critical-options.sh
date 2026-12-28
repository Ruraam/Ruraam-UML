#!/bin/sh
# Tests for scripts/check-critical-options.sh. POSIX sh, temp files only.
set -u

root=$(CDPATH= cd -- "$(dirname -- "$0")/.." && pwd)
checker="$root/scripts/check-critical-options.sh"
k5_list="$root/configs/critical-options/k5.txt"

tmp=$(mktemp -d)
trap 'rm -rf "$tmp"' EXIT INT TERM

failures=0

expect() {
    # expect <name> <wanted-exit> <list> <config>
    name=$1 wanted=$2 list=$3 config=$4
    "$checker" "$list" "$config" >"$tmp/out" 2>"$tmp/err"
    got=$?
    if [ "$got" -ne "$wanted" ]; then
        echo "FAIL $name: exit $got, wanted $wanted" >&2
        cat "$tmp/out" "$tmp/err" >&2
        failures=$((failures + 1))
    else
        echo "ok $name (exit $got)"
    fi
}

# A minimal list exercising comments, blank lines and a numeric value.
cat >"$tmp/list.txt" <<'EOF'
# comment line

CONFIG_HOSTFS=y
CONFIG_SECCOMP=y
CONFIG_NR_CPUS=4
EOF

cat >"$tmp/good.config" <<'EOF'
CONFIG_HOSTFS=y
CONFIG_SECCOMP=y
CONFIG_NR_CPUS=4
CONFIG_UNRELATED=y
EOF
expect "all present" 0 "$tmp/list.txt" "$tmp/good.config"

cat >"$tmp/downgraded.config" <<'EOF'
CONFIG_HOSTFS=y
# CONFIG_SECCOMP is not set
CONFIG_NR_CPUS=4
EOF
expect "downgraded to not set" 1 "$tmp/list.txt" "$tmp/downgraded.config"
grep -q "MISSING CONFIG_SECCOMP=y" "$tmp/err" || {
    echo "FAIL downgrade message does not name the option" >&2
    failures=$((failures + 1))
}

cat >"$tmp/module.config" <<'EOF'
CONFIG_HOSTFS=m
CONFIG_SECCOMP=y
CONFIG_NR_CPUS=4
EOF
expect "module downgrade" 1 "$tmp/list.txt" "$tmp/module.config"

cat >"$tmp/wrong-value.config" <<'EOF'
CONFIG_HOSTFS=y
CONFIG_SECCOMP=y
CONFIG_NR_CPUS=1
EOF
expect "wrong numeric value" 1 "$tmp/list.txt" "$tmp/wrong-value.config"

cat >"$tmp/absent.config" <<'EOF'
CONFIG_UNRELATED=y
EOF
expect "all absent" 1 "$tmp/list.txt" "$tmp/absent.config"

expect "missing config file" 2 "$tmp/list.txt" "$tmp/does-not-exist.config"
expect "missing list file" 2 "$tmp/does-not-exist.txt" "$tmp/good.config"

printf '# only comments\n\n' >"$tmp/empty-list.txt"
expect "empty list" 2 "$tmp/empty-list.txt" "$tmp/good.config"

printf 'NOT_AN_OPTION\n' >"$tmp/bad-list.txt"
expect "malformed list line" 2 "$tmp/bad-list.txt" "$tmp/good.config"

# The shipped K5 list must accept a .config built from its own assignments,
# and reject the same .config with one critical option removed.
grep '^CONFIG_' "$k5_list" >"$tmp/k5.config"
expect "k5 list against itself" 0 "$k5_list" "$tmp/k5.config"

grep -v '^CONFIG_HOSTFS=y$' "$tmp/k5.config" >"$tmp/k5-no-hostfs.config"
expect "k5 without hostfs" 1 "$k5_list" "$tmp/k5-no-hostfs.config"

if [ "$failures" -ne 0 ]; then
    echo "test-check-critical-options: $failures failure(s)" >&2
    exit 1
fi
echo "test-check-critical-options: all tests passed"
