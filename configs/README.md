# Configurations

`K3.config` is the final configuration of the K3-4 reference kernel,
SHA-256 `6cb0aed89b78af279abef1319d5accac525c68b74d5daaa6e0dbedf7be881ddb`.
It is the configuration artifact of record: `scripts/build-k3.sh` copies it,
runs `olddefconfig` and fails unless the resulting `.config` has exactly that
hash. Do not edit it by hand.

It was produced from the upstream ARM64 UML `defconfig` with
`STATIC_LINK`, `UML_NET_VECTOR`, `IPV6`, the K2 option set (namespaces,
seccomp, cgroups, FUSE, SquashFS, OverlayFS, loop), then `SMP`, `NR_CPUS=4`
and `CPUSETS`. The full K2 → K3 difference is 46 Kconfig consequences,
recorded in `docs/KERNEL-AUDIT-K-A0.md` §4.3.

K2, K4 and K5 configurations are deferred: K2/K4 are references only and K5
waits for the end of G2.
