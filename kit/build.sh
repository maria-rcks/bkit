#!/bin/bash
# Build a small static Linux program that starts fast: Blood emits LLVM IR, clang and lld link it
# against musl.
#   build.sh OUT FOLDER ENTRY      for example: kit/build.sh ./bed . bed.main
#   KEEP_CACHE=1   keeps Blood's block cache. Needed with threads: musl's allocator has one lock.
#   QUICK=1        links without LTO, for trying things out
# Needs Blood 0.0.22, clang 16 or newer, lld and musl-dev
# (musl-tools on Ubuntu). A package with C sources isn't supported.
set -eu
[ $# -eq 3 ] || { sed -n '4,6p' "$0" >&2; exit 2; }
kit=$(cd "$(dirname "$0")" && pwd); out=$(realpath -m "$1"); dir=$(realpath "$2"); entry=$3
w=$(mktemp -d); trap 'rm -rf "$w"' EXIT; lto=-flto=full; [ -z "${QUICK:-}" ] || lto=
(cd "$dir" && blood build "$entry" --emit ir -o "$w/ir")
if grep -q '^native-src: ' "$w/ir/MANIFEST.txt"; then echo "build.sh: $entry has C sources" >&2; exit 1; fi
cflags=$(sed -n 's/^cflags: //p' "$w/ir/MANIFEST.txt" | sed 's/-fPIC/-fno-pic/')
# The runtime's crash reporter costs seven system calls per start; the default signal action stays.
sed -i '/^@llvm.global_ctors = appending global \[1 x .*ptr @__blood_rt_init, ptr null }]$/d' "$w"/ir/*-rt.ll
# Keep pointer and data alignment intact. Only relax function entry padding.
sed -i '/^define /s/)\([a-z ]*\) align 64 #/)\1 align 16 #/' "$w"/ir/*.ll
# Blood's block cache reads /proc/self/environ and maps 2 MiB before the first allocation. Start with
# it settled as BLOOD_RT_NOCACHE=1 would leave it (0x80000000 | 0x20000000), so blocks are malloc's.
if [ -z "${KEEP_CACHE:-}" ]; then
  # Keep the runtime's other flags, including the profiler's live state. Set the two
  # bits at the read so LLVM can discard the probe, even when TLS starts zeroed.
  sed -i -E '/^define .*@blood[$]std[.]rt[.]rt_sanitize_flags[$][0-9a-f]+\(\)/,/^}/ {
    s/^  (%r_[0-9]+) = (call fastcc i64 @blood[$]std[.]rt[.]tls_get[$][0-9a-f]+\(i64 0\))$/  %kit_flags = \2\n  \1 = or i64 %kit_flags, 2684354560/
  }' "$w"/ir/*.ll
  grep -q 'or i64 %kit_flags, 2684354560' "$w"/ir/*.ll || {
    echo "the runtime's flags moved; check build.sh" >&2; exit 1
  }
fi
mkdir "$w/o"
ls "$w"/ir/*.ll | xargs -P "$(nproc)" -I{} sh -c 'clang -c '"$cflags $lto"' "$1" -o "$2/$(basename "$1").o"' _ {} "$w/o"
# Runs first and hands over to the original on a processor without AVX2.
clang -c -O2 -march=x86-64 -mno-sse -ffreestanding -fno-stack-protector -fno-pic -fno-jump-tables "$kit/start.c" -o "$w/o/start.o"
m=${MUSL:-/usr/lib/x86_64-linux-musl}
clang -O2 -march=x86-64-v3 $lto -fuse-ld=lld -static -nostdlib -Wl,--gc-sections,--icf=safe -Wl,-O2 -Wl,-s -Wl,--build-id=none \
  -Wl,-z,norelro -Wl,-z,noseparate-code -Wl,-e,kit_start "$m/crt1.o" "$m/crti.o" "$w"/o/*.o "$m/libc.a" "$(clang --print-libgcc-file-name)" "$m/crtn.o" -o "$out"
