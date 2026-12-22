# Provenance

Each file here is a machine-readable record of where an artifact came from:
pinned upstream commit, patches with their SHA-256, target and final
configuration hashes, toolchain versions and hashes, build command and
environment, artifact hashes and sizes.

- `toolchain-ndk-27.0.12077973.json` — the pinned Android NDK archive.
- `K3-4-build1.json`, `K3-4-build2.json` (and normalized builds if run) are
  produced by `scripts/build-k3.sh` into the build output directory and copied
  here once a lot is closed. They are never edited by hand.

A provenance record is not a release: consumers pin releases by hash, and no
release exists until Rom accepts a reproduction report.
