<p align="center">
  <img src="assets/ruraam-uml-logo.svg" width="500" alt="ruraam-uml logo">
</p>

<p align="center">
  <img src="https://img.shields.io/badge/Kernel-Linux_UML-E5B95C?style=flat-square&logo=linux&logoColor=white" alt="Linux UML">
  <img src="https://img.shields.io/badge/Arch-ARM64-7ED3A5?style=flat-square" alt="ARM64">
  <img src="https://img.shields.io/badge/Android-no_root-E5B95C?style=flat-square&logo=android&logoColor=white" alt="Android no root">
  <img src="https://img.shields.io/badge/KVM-not_required-7ED3A5?style=flat-square" alt="No KVM">
  <img src="https://img.shields.io/badge/Stable-K5-E5B95C?style=flat-square" alt="K5 stable">
</p>

---

*[Version française](README.fr.md)*

An independent project: an ARM64 Linux User-Mode Linux (UML) kernel
optimized to run Linux on Android, for any developer who needs it.
A real, complete Linux kernel in userspace — no root, no KVM, no
modification of the host system.

DebAI Direct and DebAI Launcher are its first users, but the kernel
does not depend on those applications to work. Any consumer-specific
need goes through a documented generic mechanism, or stays in the
application.

## K5 stable kernel release

The K5 kernel is the current stable reference, qualified on Galaxy
S24+ (Exynos 2400, Android 16) with Debian 13 and Arch ARM64 guests,
Btrfs rootfs, 4 vCPUs and seccomp mode. It is published as a pinned
release so consumers download and reuse it instead of rebuilding:
[k5-uml-arm64](https://github.com/Ruraam/Ruraam-UML/releases/tag/k5-uml-arm64)
(kernel, stub, K5.config and SHA256SUMS).

- Source base: zalexdev/linux-um-arm64@32e5e10b81d8882bdaf77b71e4106a941840c750
- libuml-k5.so SHA-256: e52578602121e0db60789f25a378acfefd41fc620d324bc8c460af2c5877a898
- libumlstub-k5.so SHA-256: 2fe92cfd72e82f6eb37c5647fcbc63472e750ec210f0fda404d0ea94c3a72d24

## Goals

- Distribution independence: ARM64 multi-distribution compatibility,
  standard Linux software with no application recompilation.
- Android without root, without KVM, without host modification.
- Portability across Exynos, Snapdragon, MediaTek and Tensor,
  studied and validated progressively — never claimed before it is
  measured. SoC-specific optimizations stay optional; the default
  behavior is generic and portable.
- Performance per watt, low memory footprint, low syscall latency.
- Optimized storage and networking.
- Optional, modular VirtIO devices: the kernel boots and works
  without a graphics backend.

## Reference platforms and honest claims

Current hardware reference: Galaxy S24+ (Exynos 2400, Android 16).
Current software reference: Debian 13 ARM64. These are the only
validated combinations today; any other distribution, SoC or Android
version is a goal until measured on a device. Documentation always
distinguishes measured fact, fact read from code, and hypothesis.

## Philosophy

Do more with existing resources. The best optimization is the
computation you never have to perform: a lean configuration, options
enabled only when a use is demonstrated, no optimization without a
measured baseline.

## Status

- **K3-4**: reference kernel (SMP 1/2/4 vCPU, `seccomp=on` required
  for SMP, `PREEMPT_VOLUNTARY`, `HZ=100`); K2 is the fallback.
- **K5**: minimal experimental kernel for the VirtIO/vhost-user
  graphics work (no DRM/GPU/audio), under validation.
- Known documented debts: K1ter CPU accounting; user/sys split
  biased by signal-delivered ticks (measure total and wall time).

First objective of this repository: faithfully reproduce K3-4 and K5
from here, before any optimization.

## Consumer contract

The kernel's public interface — binary, boot parameters, device
model (storage, network, console, hostfs, optional VirtIO) — is
documented and versioned in `docs/integration/`. Consumers pin an
exact release by hash, never a floating reference. No
application-specific shortcut lives in the kernel.

## Repository layout

- `configs/` — versioned kernel configurations and reusable
  fragments (`minimal`, `mobile`, `virtio`, `experimental`).
- `patches/` — local patches, one per file, purpose and risk in the
  header; upstream candidates flagged.
- `scripts/` — reproducible builds.
- `benchmarks/` — benchmarks and automated comparisons.
- `tests/` — regression tests.
- `docs/` — audits, measurements, benchmark protocols, limitations;
  `docs/integration/` for third-party projects.
- `provenance/` — per-build manifest: pinned upstream base, applied
  patches, configuration, artifact hash.
- `ROADMAP.md` — roadmap, independent of DebAI.
- `UPSTREAM.md` — provenance, original contributions, local fixes,
  upstream synchronization policy.

The full kernel source tree is not vendored here: the upstream base
is pinned by commit and every deviation lives in `patches/`.

## Rules

- No optimization without before/after measurement on the reference
  hardware, protocol written before the numbers. Energy is reported
  as a measured proxy (CPU time, battery drain, thermals), never as
  invented watts.
- Every binary release ships with the complete corresponding source
  archive, per GPLv2 obligations, plus configuration, patches,
  provenance manifest and known limitations.

## License

The Linux kernel is GPL-2.0; patches and configurations in this
repository are published under the same license. Scripts and
documentation are MIT unless stated otherwise.
