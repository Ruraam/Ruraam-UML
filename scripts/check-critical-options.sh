#!/bin/sh
# check-critical-options.sh — refuse a kernel .config that lost a critical option.
#
# Usage: check-critical-options.sh <critical-options.txt> <.config>
#
# The list file holds one exact assignment per line (CONFIG_FOO=y,
# CONFIG_NR_CPUS=4, ...). Blank lines and lines starting with # are ignored.
# Every assignment must appear verbatim as a whole line in the .config.
# A commented-out "# CONFIG_FOO is not set", a module "=m" downgrade, or a
# different value all count as missing and are reported by name.
#
# Exit codes: 0 = all critical options present, 1 = at least one missing,
# 2 = usage or input error. POSIX sh, no dependencies beyond grep.
set -u

if [ "$#" -ne 2 ]; then
    echo "usage: $0 <critical-options.txt> <.config>" >&2
    exit 2
fi

list=$1
config=$2

for f in "$list" "$config"; do
    if [ ! -f "$f" ] || [ ! -r "$f" ]; then
        echo "check-critical-options: cannot read $f" >&2
        exit 2
    fi
done

missing=0
checked=0

# Read the list without a pipeline so counters survive in POSIX sh.
while IFS= read -r line || [ -n "$line" ]; do
    # Trim leading/trailing whitespace.
    line=$(printf '%s' "$line" | sed 's/^[[:space:]]*//;s/[[:space:]]*$//')
    case $line in
        ''|'#'*) continue ;;
    esac
    case $line in
        CONFIG_*=*) ;;
        *)
            echo "check-critical-options: malformed line in $list: $line" >&2
            exit 2
            ;;
    esac
    checked=$((checked + 1))
    # No grep "--" separator: not guaranteed by POSIX grep, and unneeded
    # here since accepted lines always start with CONFIG_, never a dash.
    if ! grep -Fxq "$line" "$config"; then
        echo "MISSING $line (not in $config)" >&2
        # Show what the .config says about this option, if anything, so the
        # failure names the downgrade instead of just the absence.
        name=${line%%=*}
        grep -E "^#? ?${name}[= ]" "$config" >&2 || true
        missing=$((missing + 1))
    fi
done < "$list"

if [ "$checked" -eq 0 ]; then
    echo "check-critical-options: no assignments in $list" >&2
    exit 2
fi

if [ "$missing" -ne 0 ]; then
    echo "check-critical-options: $missing of $checked critical options missing from $config" >&2
    exit 1
fi

echo "check-critical-options: all $checked critical options present in $config"
exit 0
