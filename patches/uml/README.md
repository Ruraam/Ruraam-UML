# UML patch series

Patches are split by purpose:

- `functional/` — fixes or behaviour the kernel needs to be correct (today: CPU
  time accounting only);
- `optimization/` — performance work, allowed only after a measured baseline
  (K-A2) exists. None is present.

Naming: `NNNN-short-name.patch`, applied in numeric order. A patch keeps its
original bytes: metadata (origin, purpose, risk, upstream status) lives here
and in `UPSTREAM.md`, never inside the diff, so its SHA-256 can be verified
against the provenance record.

## functional/0001-cpu-accounting-k1bis.patch

- Origin: Ruraam-UML / DebAI-Launcher kernel work, documented in
  `docs/BACKEND19.md` of DebAI-Launcher.
- SHA-256: `56f5393b6628cd5aebb4b05641380181f27245fce028c0fe202841adf5d2fc40`.
- Size: 93 lines, 5 files (`arch/um/include/asm/processor-generic.h`,
  `arch/um/include/shared/skas/skas.h`, `arch/um/kernel/skas/process.c`,
  `arch/um/kernel/time.c`, `arch/um/os-Linux/skas/process.c`).
- Purpose: mark the interrupted context as guest user while the stub runs
  guest code, so the UML tick can attribute `is_user` per task.
- Dependencies: none beyond Linux 7.2-rc4 UML ARM64.
- Expected benefit: CPU time is accounted instead of being credited to system
  time; measured in BACKEND19.
- Known limitation: the tick is a host signal delivered late, so the user/sys
  split remains biased (K1ter is still owed). Total CPU time is the trusted
  number.
- Risks: adds a field to `thread_struct`; a wrong flag would mis-account CPU
  time, not corrupt memory.
- Current necessity: yes for K2/K3-4. Upstream candidacy: no, as is.
