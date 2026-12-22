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
	# Defaults reproduce the historical K3-4 build stamp; each value can be
	# overridden to test one variable at a time.
	if [ "${NORMALIZE_DATE:-0}" = 1 ]; then
		# Faking date keeps the two-pass UTS_VERSION structure of a real
		# build (the temporary pass stays "# SMP "), unlike setting
		# KBUILD_BUILD_TIMESTAMP, which fills the temporary pass too and
		# grows linux_banner by 32 bytes.
		mkdir -p "$out/norm-bin"
		cat > "$out/norm-bin/date" <<EOS
#!/bin/sh
case "\$*" in
""|"-u") echo "${NORMALIZE_DATE_STRING:-Sun Dec 20 20:03:47 UTC 2026}" ;;
*) exec /bin/date "\$@" ;;
esac
EOS
		chmod +x "$out/norm-bin/date"
		export PATH="$out/norm-bin:$PATH"
	else
		export KBUILD_BUILD_TIMESTAMP="${NORMALIZE_TIMESTAMP:-Sun Dec 20 20:03:47 UTC 2026}"
	fi
	export KBUILD_BUILD_USER="${NORMALIZE_USER:-ruraam}"
	export KBUILD_BUILD_HOST="${NORMALIZE_HOST:-build}"
	export SOURCE_DATE_EPOCH="${NORMALIZE_EPOCH:-1797797027}"
	# Neutralize the absolute source path in debug info and __FILE__ macros.
	# -ffile-prefix-map implies the macro and debug maps; -fdebug-prefix-map
	# is passed explicitly so the debug mapping is stated, not implied.
	norm_from="${NORMALIZE_PREFIX_FROM:-$src}"
	norm_to="${NORMALIZE_PREFIX_TO:-/build/ruraam-uml}"
	if [ "${NORMALIZE_FILE_MAP:-1}" = 1 ]; then
		norm_flags="-ffile-prefix-map=$norm_from=$norm_to -fdebug-prefix-map=$norm_from=$norm_to"
	else
		# Debug-only variant: no -fmacro-prefix-map, so __FILE__ strings are
		# left untouched (the file map was observed to strip "./" from them).
		norm_flags="-fdebug-prefix-map=$norm_from=$norm_to"
	fi
	export KCFLAGS="$norm_flags ${KCFLAGS:-}"
	export KAFLAGS="$norm_flags ${KAFLAGS:-}"
	export KCPPFLAGS="$norm_flags ${KCPPFLAGS:-}"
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

if [ "$normalize" = 1 ]; then
	# Prove the prefix maps covered every target object: the source path must
	# not survive in any object or in the linked kernel.
	escaped=$( { find . -name '*.o' -print0 | xargs -0 grep -a -l -F -- "$src" 2>/dev/null || true; grep -a -l -F -- "$src" vmlinux 2>/dev/null || true; } | head -20)
	[ -z "$escaped" ] || die "normalization missed the source path in: $escaped"
fi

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

PROV_VARIANT=K3-4 \
PROV_SRC="$src" PROV_PIN="$PIN" PROV_PATCH_SHA="$PATCH_SHA" \
PROV_CONFIG_SHA="$CONFIG_SHA" PROV_FINAL_CONFIG="$final_config" PROV_CONFIG_DELTA="$config_delta" \
PROV_NDK_REV="$NDK_REV" PROV_NDK_ARCHIVE_SHA="${NDK_ARCHIVE_SHA256:-}" PROV_NDK_DIR="$ndk" \
PROV_CLANG="$clang_ver" PROV_LLD="$lld_ver" PROV_MAKE="$make_ver" PROV_FLEX="$flex_ver" \
PROV_BISON="$bison_ver" PROV_BC="$bc_ver" PROV_PATCH="$patch_ver" \
PROV_UNAME="$uname_s" PROV_DISTRO="$distro" PROV_ARCH="$host_arch" PROV_CPUS="$host_cpus" \
PROV_LOCALE="$locale_s" PROV_PYTHON="$python_v" PROV_BINUTILS="$binutils_v" PROV_PAHOLE="$pahole_v" \
PROV_JOBS="$jobs" PROV_NORMALIZE="$normalize" PROV_HOSTCC="${HOSTCC_CMD:-clang}" PROV_HOSTCXX="${HOSTCXX_CMD:-clang++}" \
PROV_KB_T="${KBUILD_BUILD_TIMESTAMP:-}" PROV_KB_U="${KBUILD_BUILD_USER:-}" PROV_KB_H="${KBUILD_BUILD_HOST:-}" \
PROV_UTC="$utc" PROV_KERNEL_SHA="$kernel_sha" PROV_STUB_SHA="$stub_sha" \
PROV_KERNEL_SIZE="$kernel_size" PROV_STUB_SIZE="$stub_size" PROV_REF_SHA="$REFERENCE_KERNEL_SHA" \
python3 - "$out/provenance.json" <<'PY'
import json, os, sys
e = os.environ
p = {
  "variant": e["PROV_VARIANT"],
  "source": {
    "repo": "zalexdev/linux-um-arm64",
    "commit": e["PROV_PIN"],
    "linux_version": "7.2.0-rc4",
    "tree": e["PROV_SRC"]
  },
  "patches": [{
    "file": "patches/uml/functional/0001-cpu-accounting-k1bis.patch",
    "sha256": e["PROV_PATCH_SHA"],
    "class": "functional"
  }],
  "config": {
    "file": "configs/K3.config",
    "sha256": e["PROV_CONFIG_SHA"],
    "final_sha256": e["PROV_FINAL_CONFIG"],
    "probe_delta": e["PROV_CONFIG_DELTA"]
  },
  "toolchain": {
    "ndk": e["PROV_NDK_REV"],
    "ndk_archive_sha256": e["PROV_NDK_ARCHIVE_SHA"],
    "ndk_source_properties": e["PROV_NDK_DIR"] + "/source.properties",
    "clang": e["PROV_CLANG"],
    "lld": e["PROV_LLD"],
    "make": e["PROV_MAKE"],
    "flex": e["PROV_FLEX"],
    "bison": e["PROV_BISON"],
    "bc": e["PROV_BC"],
    "patch": e["PROV_PATCH"],
    "target": "aarch64-linux-android30"
  },
  "host": {
    "uname": e["PROV_UNAME"],
    "distribution": e["PROV_DISTRO"],
    "arch": e["PROV_ARCH"],
    "cpus": int(e["PROV_CPUS"]),
    "locale": e["PROV_LOCALE"],
    "python": e["PROV_PYTHON"],
    "binutils_ld": e["PROV_BINUTILS"],
    "pahole": e["PROV_PAHOLE"]
  },
  "build": {
    "command": "make ARCH=um SUBARCH=arm64 LLVM=1 CLANG_TARGET_FLAGS_arm64=aarch64-linux-android30 CC=<clang-no-pie> HOSTCC=<hostcc> HOSTCXX=<hostcxx> KBUILD_LDFLAGS=-z norelro -j<jobs> linux",
    "jobs": int(e["PROV_JOBS"]),
    "normalized": e["PROV_NORMALIZE"] == "1",
    "hostcc": e["PROV_HOSTCC"],
    "hostcxx": e["PROV_HOSTCXX"],
    "kbuild_build_timestamp": e["PROV_KB_T"],
    "kbuild_build_user": e["PROV_KB_U"],
    "kbuild_build_host": e["PROV_KB_H"],
    "date_utc": e["PROV_UTC"]
  },
  "artifacts": {
    "linux": {"sha256": e["PROV_KERNEL_SHA"], "size": int(e["PROV_KERNEL_SIZE"])},
    "stub_exe": {"sha256": e["PROV_STUB_SHA"], "size": int(e["PROV_STUB_SIZE"])}
  },
  "reference": {
    "historical_linux_sha256": e["PROV_REF_SHA"],
    "match": e["PROV_KERNEL_SHA"] == e["PROV_REF_SHA"]
  }
}
json.dump(p, open(sys.argv[1], "w"), indent=2)
open(sys.argv[1], "a").write("\n")
PY

cp -f linux "$out/linux"
cp -f arch/um/kernel/skas/stub_exe "$out/stub_exe"
cp -f .config "$out/.config"
cp -f System.map "$out/System.map"
( cd "$out" && sha256sum linux stub_exe .config System.map > SHA256SUMS )

echo "kernel: $kernel_sha ($kernel_size bytes)"
echo "stub:   $stub_sha ($stub_size bytes)"
echo "config: $final_config"
echo "reference match: $([ "$kernel_sha" = "$REFERENCE_KERNEL_SHA" ] && echo yes || echo no)"
