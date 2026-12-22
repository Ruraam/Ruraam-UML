# Roadmap — Ruraam-UML

Independent of DebAI. Each step ends with a measured verdict;
nothing is claimed before it runs on a device.

## Phase 0 — Faithful reproduction (current)

- Audit of the existing kernels (K3-4 reference, K2 fallback,
  K5 experimental) and of every coupling to DebAI or Debian.
- Reproduce K3-4 and K5 builds from this repository: same upstream
  base, same patches, same configurations, provenance manifest,
  behavior compared on the reference device.
- No optimization in this phase. DebAI development is not disturbed;
  consumers keep pinning their current kernels until reproduction
  is proven.

## Phase 1 — Reproducible releases

- `scripts/` reproducible build, config fragments
  (`minimal`, `mobile`, `virtio`, `experimental`).
- Release format: binary, complete corresponding source archive
  (GPLv2), configuration, patches, provenance, known limitations.
- Regression tests (`tests/`) and benchmark protocol
  (`benchmarks/`), process creation first (known bottleneck:
  fork+exec ≈ 3.3× slower under UML).

## Phase 2 — Measured optimization

- One bounded lot at a time, baseline first: syscall latency,
  memory footprint, storage, network, idle and energy proxy.
- Generic portable behavior by default; SoC-specific optimizations
  optional and separately measured.

## Phase 3 — Portability

- Second distribution boot proof, then additional SoCs
  (Snapdragon, MediaTek, Tensor) as hardware becomes available,
  including 4 KiB vs 16 KiB page-size validation.
- `docs/integration/` completed from a real third-party consumer.

## Later, undecided

- Generalization of the debai-wl graphics transport for other
  projects, without breaking existing compatibility. It keeps its
  current name while the G2 graphics work is in progress.
