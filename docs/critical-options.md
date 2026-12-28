# Critical Kconfig options

A kernel configuration fragment only states intent. `olddefconfig` silently
drops or downgrades any option whose dependencies are unmet, whose name
changed upstream, or which was applied in the wrong order — and the build
still succeeds, producing a kernel that cannot boot its guest. This happened
in spirit often enough in consumer workflows (assertions discovered one CI
run at a time) that the check now belongs to this repository, as a rule every
variant carries, not as a loop copied into each consumer.

## The rule

For each kernel variant, `configs/critical-options/<variant>.txt` lists the
exact assignments that must survive into the final `.config`. After
`olddefconfig`, and before compiling, the build runs:

```sh
scripts/check-critical-options.sh configs/critical-options/k5.txt .config
```

Exit code 0 means every critical assignment is present verbatim. Exit code 1
names each missing assignment and shows what the `.config` says about that
option instead (`# CONFIG_SECCOMP is not set`, `=m`, a different value), so
the failure reads as a diagnosis, not a mystery. Exit code 2 is a usage or
input error, including an empty or malformed list: a check that checks
nothing must never pass.

## Current lists

- `k5.txt` — the K5 variant (DebAI VirtIO transport, 4 vCPUs, ZRAM, Btrfs
  root). Provenance: the canonical K5 fragment in Ruraam/APKarchy
  (`config/K5.config`), cross-checked against the assertion loop already
  running in the APKarchy K5 workflow, which additionally pins
  `CONFIG_HZ=100`. Consumers building K5 today can replace their inline loop
  with this list and checker; nothing about the kernel changes.

Further variants (K3-4 reproduction, future minimal/mobile fragments) get
their own list when their build lands here, derived from their qualified
configuration — never copied from another variant on assumption.

## Changing a list

Adding or removing an option is a kernel contract change: it needs the same
explicit decision as changing the configuration fragment itself, with the
reason in the commit message. Removing an option to make a red build green,
without that decision, defeats the purpose; the correct fix is in the
fragment, the dependencies, or the decision record.

## Tests

`tests/test-check-critical-options.sh` covers the pass case, downgrade to
not-set, module downgrade, wrong numeric value, total absence, missing
files, empty and malformed lists, and the shipped K5 list against itself
with and without `CONFIG_HOSTFS`. CI runs it whenever the checker, the
lists, or the tests change (`.github/workflows/critical-options.yml`).

## CI workflow to add

The GitHub integration used to land this lot cannot write files under
`.github/workflows/` (403 on tree creation), so the workflow below is
recorded here verbatim, ready to be added as
`.github/workflows/critical-options.yml` by whoever holds workflow
permission. Until then, the checker tests run locally and in consumer
builds; no CI in this repository runs them yet.

```yaml
name: critical-options

on:
  push:
    paths:
      - "configs/critical-options/**"
      - "scripts/check-critical-options.sh"
      - "tests/test-check-critical-options.sh"
      - ".github/workflows/critical-options.yml"
  pull_request:
    paths:
      - "configs/critical-options/**"
      - "scripts/check-critical-options.sh"
      - "tests/test-check-critical-options.sh"
      - ".github/workflows/critical-options.yml"

permissions:
  contents: read

jobs:
  checker-tests:
    runs-on: ubuntu-24.04
    steps:
      - uses: actions/checkout@v4
      - name: Run checker tests
        run: sh tests/test-check-critical-options.sh
      - name: Shell syntax check
        run: |
          sh -n scripts/check-critical-options.sh
          sh -n tests/test-check-critical-options.sh
```
