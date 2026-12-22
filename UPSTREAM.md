# Upstream — provenance and synchronization policy

## Provenance

- Kernel base: `https://github.com/zalexdev/linux-um-arm64`, branch `um-arm64`,
  commit `32e5e10b81d8882bdaf77b71e4106a941840c750` (Linux 7.2.0-rc4). The
  branch HEAD was still that commit when checked on 2026-12-22.
- K3-4 reference: target configuration
  `6cb0aed89b78af279abef1319d5accac525c68b74d5daaa6e0dbedf7be881ddb`
  (`configs/K3.config`), functional patch
  `56f5393b6628cd5aebb4b05641380181f27245fce028c0fe202841adf5d2fc40`,
  historical kernel SHA-256
  `63a154068fb11a29bbea075607f76191a0372485bb6b55bb7f7f9faad7f8a0c9`.
- K2 and K5 provenance is kept in `provenance/` when published. K5 is deferred
  until G2 ends and its toolchain is clarified.
- The full kernel tree is not vendored in this repository. Every deviation from
  the pinned base lives in `patches/`, classified as `functional/` or
  `optimization/`; patch metadata (purpose, risk, origin) is in
  `patches/uml/README.md` so the patch bytes stay verifiable.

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
