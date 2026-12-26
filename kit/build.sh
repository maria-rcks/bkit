#!/bin/bash
# Build a small static Linux program that starts fast: Blood emits LLVM IR, clang and lld link it
# against musl.
#   build.sh OUT FOLDER ENTRY      for example: kit/build.sh ./bed . bed.main
#   KEEP_CACHE=1   keeps Blood's block cache. Needed with threads: musl's allocator has one lock.
#   QUICK=1        links without LTO, for trying things out
# Needs Blood 0.0.22 or 0.0.23, clang 16 or newer, lld and musl-dev (musl-tools on Ubuntu). A package with C
# sources isn't supported.
set -eu
[ $# -eq 3 ] || { sed -n '4,6p' "$0" >&2; exit 2; }
kit=$(cd "$(dirname "$0")" && pwd); out=$(realpath -m "$1"); dir=$(realpath "$2"); entry=$3
w=$(mktemp -d); trap 'rm -rf "$w"' EXIT; lto=-flto=full; [ -z "${QUICK:-}" ] || lto=
(cd "$dir" && blood build "$entry" --emit ir -o "$w/ir")
if grep -q '^native-src: ' "$w/ir/MANIFEST.txt"; then echo "build.sh: $entry has C sources" >&2; exit 1; fi
cflags=$(sed -n 's/^cflags: //p' "$w/ir/MANIFEST.txt" | sed 's/-fPIC/-fno-pic/')
# The runtime's crash reporter costs seven system calls per start; the default signal action stays.
sed -i '/^@llvm.global_ctors = /d' "$w"/ir/*.ll
# Blood's block cache reads /proc/self/environ and maps 2 MiB before the first allocation. Start with
# it settled as BLOOD_RT_NOCACHE=1 would leave it (0x80000000 | 0x20000000), so blocks are malloc's.
if [ -z "${KEEP_CACHE:-}" ]; then
  # Both runtimes read the flags at tls_get(0). Check the offset and masks before changing that word.
  moved() { echo "the runtime's thread state moved; check build.sh" >&2; exit 1; }
  awk '
    /^define hidden .*@blood\$std\.rt\.rt_sanitize_flags\$/, /^}/ {
      if (/rt\.tls_get\$[0-9a-f]+\(i64 0\)$/) flags++
      if (/ = and i64 .*, 2147483648$/) ready++
    }
    /^define hidden .*@blood\$std\.rt\.rt_nocache_enabled\$/, /^}/ {
      if (/ = and i64 .*, 536870912$/) nocache++
    }
    END { exit !(flags == 1 && ready == 1 && nocache == 1) }
  ' "$w"/ir/*-shard_std_*.ll || moved
  # Use 0.0.22's 512-byte layout for both. Only 0.0.22 starts with bit 32 set.
  tls='@__blood_rt_tls = hidden thread_local(initialexec) global'
  case $(grep -h '^@__blood_rt_tls = ' "$w"/ir/*-rt.ll) in
    "$tls { i64, [63 x i64] } { i64 4294967296, [63 x i64] zeroinitializer }, align 16") initial=4294967296 ;;
    "$tls [512 x i8] zeroinitializer, align 16") initial=0 ;;
    *) moved ;;
  esac
  flags=$((initial | 0x80000000 | 0x20000000))
  sed -i "/^@__blood_rt_tls = /c\\$tls { i64, [63 x i64] } { i64 $flags, [63 x i64] zeroinitializer }, align 16" "$w"/ir/*-rt.ll
fi
mkdir "$w/o"
# Runs first as __wrap_main (baseline x86-64, no AVX/SSE) and hands over to the original without AVX2.
cp -r "$kit/start" "$w/start"
(cd "$w/start" && BLOOD_CPU=-march=x86-64 blood build bkit_start.main --emit ir -o "$w/start_ir") &
start_pid=$!
ls "$w"/ir/*.ll | xargs -P "$(nproc)" -I{} sh -c 'clang -c '"$cflags $lto"' "$1" -o "$2/$(basename "$1").o"' _ {} "$w/o"
wait "$start_pid"
start_ll=$(grep -l 'define.*@__wrap_main' "$w"/start_ir/*.ll)
sed -i 's/^define hidden fastcc /define internal fastcc /' "$start_ll"
base_flags="-O2 -march=x86-64 -mno-sse -fno-stack-protector -fno-pic -fno-jump-tables -ffunction-sections -fdata-sections"
clang -c $base_flags -Wno-override-module "$start_ll" -o "$w/o/start-blood.o"
clang -c $base_flags -ffreestanding "$kit/start.c" -o "$w/o/start-cpuid.o"
m=${MUSL:-/usr/lib/x86_64-linux-musl}
clang -O2 -march=x86-64-v3 $lto -fuse-ld=lld -static -nostdlib -Wl,--gc-sections -Wl,-O2 -Wl,-s -Wl,--build-id=none \
  -Wl,-z,norelro -Wl,-z,noseparate-code -Wl,--wrap=main "$m/crt1.o" "$m/crti.o" "$w"/o/*.o "$m/libc.a" "$(clang --print-libgcc-file-name)" "$m/crtn.o" -o "$out"
