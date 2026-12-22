# Upstream — provenance and synchronization policy

## Provenance

- Kernel base: Linux User-Mode Linux, ARM64. Exact upstream source
  and pinned commit for each variant (K3-4, K2, K5) are recorded in
  `provenance/` — to be filled by the Phase 0 audit, not guessed.
- The full kernel tree is not vendored in this repository. Every
  deviation from the pinned base lives in `patches/`, one patch per
  file, with purpose, risk and origin in its header.

## Contributions and local fixes

Each patch is classified in its header:

- **original** — written for Ruraam-UML;
- **local fix** — corrects an upstream or integration issue, kept
  until upstream carries an equivalent;
- **backport** — taken from a newer upstream, with its source commit.

Known original work includes the K1/K1bis CPU-accounting changes
(documented limitation, K1ter still owed) and the K5 minimal
VirtIO/vhost-user configuration. The Phase 0 audit completes this
inventory with sources.

## Synchronization policy

- Upstream moves are explicit lots, never automatic: new pinned
  base, patch-by-patch rebase, configuration diff reviewed,
  regression tests and reference-device measurements before any
  consumer is asked to move.
- A patch that upstream accepts is dropped here at the next sync,
  with the upstream commit recorded.
- Consumers pin releases by hash; an upstream sync never changes a
  published release.

## License compliance

Binary releases ship with the complete corresponding source archive
(GPLv2), the exact configuration and the patch series that produced
them.
