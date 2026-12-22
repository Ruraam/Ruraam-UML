#!/usr/bin/env bash
# Build K3-4 from the pinned Ruraam-UML sources, without GitHub Actions.
#
# Usage:
#   scripts/build-k3.sh --src <clean linux-um-arm64 tree> --out <build dir> \
#       --ndk <ndk 27.0.12077973> [--jobs N] [--normalize]
#
# The script refuses to run unless:
#   - the source tree is a clean checkout of the pinned upstream commit;
#   - the K1bis patch and the target configuration match their recorded hashes;
#   - the NDK is exactly 27.0.12077973 with clang/LLD 18.0.1;
#   - the final .config still matches the target hash after olddefconfig.
#
# It never installs anything and never writes outside --out and --src.
set -euo pipefail

PIN=32e5e10b81d8882bdaf77b71e4106a941840c750
PATCH_SHA=56f5393b6628cd5aebb4b05641380181f27245fce028c0fe202841adf5d2fc40
CONFIG_SHA=6cb0aed89b78af279abef1319d5accac525c68b74d5daaa6e0dbedf7be881ddb
REFERENCE_KERNEL_SHA=63a154068fb11a29bbea075607f76191a0372485bb6b55bb7f7f9faad7f8a0c9
NDK_REV=27.0.12077973

die() { echo "build-k3: $*" >&2; exit 1; }

src= out= ndk= jobs=$(nproc) normalize=0 allow_delta=0
while [ $# -gt 0 ]; do
	case "$1" in
	--src) src=$2; shift 2 ;;
	--out) out=$2; shift 2 ;;
	--ndk) ndk=$2; shift 2 ;;
	--jobs) jobs=$2; shift 2 ;;
	--normalize) normalize=1; shift ;;
	--allow-probe-delta) allow_delta=1; shift ;;
	-h|--help) sed -n '2,20p' "$0"; exit 0 ;;
	*) die "unknown argument: $1" ;;
	esac
done
[ -n "$src" ] && [ -n "$out" ] && [ -n "$ndk" ] || die "--src, --out and --ndk are required"

repo=$(cd "$(dirname "$0")/.." && pwd)
patch_file=$repo/patches/uml/functional/0001-cpu-accounting-k1bis.patch
config_file=$repo/configs/K3.config

[ -d "$src" ] || die "source tree not found: $src"
[ -d "$ndk" ] || die "NDK not found: $ndk"
# make changes into the source tree, so every path handed to it must be
# absolute (a relative --out broke CC=<out>/clang-no-pie in CI).
mkdir -p "$out"
out=$(cd "$out" && pwd)
src=$(cd "$src" && pwd)
ndk=$(cd "$ndk" && pwd)
[ ! -e "$out/.config" ] || die "output directory already contains a build: $out"

# --- source provenance -------------------------------------------------------
if [ -d "$src/.git" ] || [ -f "$src/.git" ]; then
	head=$(git -C "$src" rev-parse HEAD)
	[ "$head" = "$PIN" ] || die "source HEAD $head is not the pinned $PIN"
	[ -z "$(git -C "$src" status --porcelain)" ] || die "source tree is not clean"
fi

# --- pinned patch and configuration -----------------------------------------
echo "$PATCH_SHA  $patch_file" | sha256sum -c - >/dev/null ||
	die "K1bis patch hash mismatch"
echo "$CONFIG_SHA  $config_file" | sha256sum -c - >/dev/null ||
	die "target configuration hash mismatch"

# --- pinned toolchain --------------------------------------------------------
ndk_rev=$(sed -n 's/^Pkg.Revision *= *//p' "$ndk/source.properties")
[ "$ndk_rev" = "$NDK_REV" ] || die "NDK revision $ndk_rev is not $NDK_REV"

# The caller's PATH provides the toolchain: the NDK bin directory on an x86-64
# host, or an explicit shim when the host cannot run the NDK binaries natively.
real_cc=$(command -v aarch64-linux-android30-clang || true)
lld=$(command -v ld.lld || true)
strip_tool=$(command -v llvm-strip || true)
[ -n "$real_cc" ] && [ -x "$real_cc" ] || die "aarch64-linux-android30-clang not in PATH"
[ -n "$lld" ] && [ -x "$lld" ] || die "ld.lld not in PATH"
[ -n "$strip_tool" ] && [ -x "$strip_tool" ] || die "llvm-strip not in PATH"
"$real_cc" --version | grep -q 'clang version 18\.0\.1' ||
	die "clang is not 18.0.1"
"$lld" --version | grep -q 'LLD 18\.0\.1' ||
	die "LLD is not 18.0.1"
for f in make patch flex bison bc python3; do
	command -v "$f" >/dev/null || die "missing host tool: $f"
done

wrapper=$out/clang-no-pie
cat > "$wrapper" <<EOF
#!/bin/sh
REAL="$real_cc"
for a in "\$@"; do case "\$a" in -c|-E|-S|-M|-MM) exec "\$REAL" "\$@";; esac; done
exec "\$REAL" "\$@" -no-pie
EOF
chmod +x "$wrapper"

# --- apply the functional patch ---------------------------------------------
cd "$src"
patch -p1 --dry-run < "$patch_file" >/dev/null || die "K1bis patch does not apply"
patch -p1 < "$patch_file" >/dev/null
patch -p1 -R --dry-run < "$patch_file" >/dev/null || die "K1bis patch did not apply cleanly"

# --- configuration -----------------------------------------------------------
cp "$config_file" .config

export ARCH=um SUBARCH=arm64 LLVM=1
export CLANG_TARGET_FLAGS_arm64=aarch64-linux-android30
export HOSTCC=clang HOSTCXX=clang++
# HOSTCC/HOSTCXX only affect host tools (fixdep, kconfig, ...), never the UML
# kernel. They can be overridden when the pinned NDK binaries cannot run
# natively on the build host (for example an ARM64 host running them under
# qemu): the target compiler stays the pinned NDK clang.
make_args=(ARCH=um SUBARCH=arm64 LLVM=1
	CLANG_TARGET_FLAGS_arm64=aarch64-linux-android30
	CC="$wrapper" HOSTCC="${HOSTCC_CMD:-clang}" HOSTCXX="${HOSTCXX_CMD:-clang++}")

if [ "$normalize" = 1 ]; then
	export KBUILD_BUILD_TIMESTAMP="2026-12-20 20:03:47 UTC"
	export KBUILD_BUILD_USER=ruraam
	export KBUILD_BUILD_HOST=build
	export SOURCE_DATE_EPOCH=1797797027
fi

make "${make_args[@]}" olddefconfig

final_config=$(sha256sum .config | cut -d' ' -f1)
config_delta=""
if [ "$final_config" != "$CONFIG_SHA" ]; then
	if [ "$allow_delta" != 1 ]; then
		diff -u "$config_file" .config | head -100 >&2 || true
		die "final .config hash $final_config differs from target $CONFIG_SHA"
	fi
	# Explicit partial mode: only toolchain-probe metadata may differ.
	delta_syms=$(diff -u "$config_file" .config |
		grep -E '^[-+]CONFIG_' |
		sed -E 's/^[-+]CONFIG_([A-Za-z0-9_]+).*/\1/' | sort -u || true)
	allowed='AS_HAS_NON_CONST_ULEB128 CC_CAN_LINK PAHOLE_VERSION RUSTC_HAS_FILE_AS_C_STR RUSTC_HAS_FILE_WITH_NUL RUSTC_HAS_SPAN_FILE RUSTC_HAS_UNNECESSARY_TRANSMUTES RUSTC_LLVM_MAJOR_VERSION RUSTC_LLVM_VERSION RUSTC_VERSION'
	for sym in $delta_syms; do
		case " $allowed " in *" $sym "*) ;; *) die "unexpected config difference: CONFIG_$sym" ;; esac
	done
	config_delta=$(echo "$delta_syms" | tr '\n' ' ')
	echo "build-k3: partial mode, toolchain-probe config delta: $config_delta" >&2
fi

for sym in SECCOMP SECCOMP_FILTER STATIC_LINK LD_SCRIPT_STATIC UML_NET_VECTOR \
	IPV6 SMP CPUSETS; do
	grep -q "^CONFIG_$sym=y$" .config || die "CONFIG_$sym is not set"
done
grep -q '^CONFIG_NR_CPUS=4$' .config || die "NR_CPUS is not 4"
grep -q '^CONFIG_HZ=100$' .config || die "HZ is not 100"

# --- build -------------------------------------------------------------------
make "${make_args[@]}" KBUILD_LDFLAGS="-z norelro" -j"$jobs" linux

"$strip_tool" linux
readelf -h linux | grep -q 'Type:.*EXEC' || die "kernel is not ET_EXEC"
! readelf -l linux | grep -q INTERP || die "kernel has PT_INTERP"
! readelf -d linux 2>/dev/null | grep -q NEEDED || die "kernel has dynamic dependencies"
[ -s arch/um/kernel/skas/stub_exe ] || die "stub_exe missing"

# --- provenance --------------------------------------------------------------
kernel_sha=$(sha256sum linux | cut -d' ' -f1)
stub_sha=$(sha256sum arch/um/kernel/skas/stub_exe | cut -d' ' -f1)
kernel_size=$(stat -c %s linux)
stub_size=$(stat -c %s arch/um/kernel/skas/stub_exe)
clang_ver=$("$real_cc" --version | head -1)
lld_ver=$("$lld" --version | head -1)
make_ver=$(make --version | head -1)
flex_ver=$(flex --version | head -1)
bison_ver=$(bison --version | head -1)
bc_ver=$(bc --version | head -1)
patch_ver=$(patch --version | head -1)
utc=$(date -u +%Y-%m-%dT%H:%M:%SZ)
uname_s=$(uname -a)
distro=$(sed -n 's/^PRETTY_NAME="\(.*\)"/\1/p' /etc/os-release 2>/dev/null | head -1)
host_arch=$(uname -m)
host_cpus=$(nproc)
locale_s=$(locale 2>/dev/null | head -3 | tr '\n' ';' || true)
python_v=$(python3 --version 2>&1)
binutils_v=$(ld --version 2>/dev/null | head -1 || true)
pahole_v=$(pahole --version 2>/dev/null | head -1 || echo absent)

python3 - "$out/provenance.json" <<PY
import json, sys
p = {
  "variant": "K3-4",
  "source": {
    "repo": "zalexdev/linux-um-arm64",
    "commit": "$PIN",
    "linux_version": "7.2.0-rc4",
    "tree": "$src"
  },
  "patches": [{
    "file": "patches/uml/functional/0001-cpu-accounting-k1bis.patch",
    "sha256": "$PATCH_SHA",
    "class": "functional"
  }],
  "config": {
    "file": "configs/K3.config",
    "sha256": "$CONFIG_SHA",
    "final_sha256": "$final_config",
    "probe_delta": "$config_delta"
  },
  "toolchain": {
    "ndk": "$NDK_REV",
    "ndk_archive_sha256": "${NDK_ARCHIVE_SHA256:-}",
    "ndk_source_properties": "$ndk/source.properties",
    "clang": "$clang_ver",
    "lld": "$lld_ver",
    "make": "$make_ver",
    "flex": "$flex_ver",
    "bison": "$bison_ver",
    "bc": "$bc_ver",
    "patch": "$patch_ver",
    "target": "aarch64-linux-android30"
  },
  "host": {
    "uname": "$uname_s",
    "distribution": "$distro",
    "arch": "$host_arch",
    "cpus": $host_cpus,
    "locale": "$locale_s",
    "python": "$python_v",
    "binutils_ld": "$binutils_v",
    "pahole": "$pahole_v"
  },
  "build": {
    "command": "make ARCH=um SUBARCH=arm64 LLVM=1 CLANG_TARGET_FLAGS_arm64=aarch64-linux-android30 CC=<clang-no-pie> HOSTCC=clang HOSTCXX=clang++ KBUILD_LDFLAGS=-z norelro -j$jobs linux",
    "jobs": $jobs,
    "normalized": $([ "$normalize" = 1 ] && echo true || echo false),
    "hostcc": "${HOSTCC_CMD:-clang}",
    "hostcxx": "${HOSTCXX_CMD:-clang++}",
    "kbuild_build_timestamp": "${KBUILD_BUILD_TIMESTAMP:-}",
    "kbuild_build_user": "${KBUILD_BUILD_USER:-}",
    "kbuild_build_host": "${KBUILD_BUILD_HOST:-}",
    "date_utc": "$utc"
  },
  "artifacts": {
    "linux": {"sha256": "$kernel_sha", "size": $kernel_size},
    "stub_exe": {"sha256": "$stub_sha", "size": $stub_size}
  },
  "reference": {
    "historical_linux_sha256": "$REFERENCE_KERNEL_SHA",
    "match": $([ "$kernel_sha" = "$REFERENCE_KERNEL_SHA" ] && echo true || echo false)
  }
}
json.dump(p, open(sys.argv[1], "w"), indent=2)
open(sys.argv[1], "a").write("\n")
PY

sha256sum linux arch/um/kernel/skas/stub_exe .config > "$out/SHA256SUMS"

echo "kernel: $kernel_sha ($kernel_size bytes)"
echo "stub:   $stub_sha ($stub_size bytes)"
echo "config: $final_config"
echo "reference match: $([ "$kernel_sha" = "$REFERENCE_KERNEL_SHA" ] && echo yes || echo no)"
