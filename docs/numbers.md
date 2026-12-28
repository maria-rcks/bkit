# Echo benchmark published December 26, 2026

[Commit `612553b`](https://github.com/maria-rcks/bkit/commit/612553bc90e7565343043e547c6d10d189a02dc2) published these results. The report does not identify the exact source revision tested. The [Linux startup fallback](https://github.com/maria-rcks/bkit/commit/e4944b5a90c898bfb10b28adb52fc2d95405598f) and [original lookup](https://github.com/maria-rcks/bkit/commit/e385a52cc9de40c686ee2f50ce86794ab7e58d8b) changed afterward. These measurements do not describe current `main`.

Median wall-clock time per call of the `example` `echo` tool and available equivalents on a Linux x86-64 virtual machine, in microseconds. Lower is better.

## Plain call (`echo hello world`)

| Tool | Median (µs) | IQR (µs) | vs GNU `echo` | Binary |
|---|---:|---:|---:|---|
| `bkit` (`kit/build.sh`) | 182 | 166–202 | 2.4× faster | 183 KB, static musl |
| `bkit` (`KEEP_CACHE=1`) | 229 | 212–258 | 1.9× faster | 183 KB, static musl |
| BusyBox `echo` (1.36.1) | 324 | 303–362 | 1.3× faster | 2.1 MB, static |
| GNU `echo` (coreutils 9.4) | 433 | 406–474 | 1.0× | 35 KB, dynamic glibc |
| Plain `blood build` | 472 | 446–525 | 1.1× slower | 170 KB, dynamic glibc |

## Handover and disabled calls (losses)

For both `-n` and `BLOOD_TOOLS_OFF=1`, the example started up and then ran `/usr/bin/echo` through `execv`. Both cases were slower than calling GNU `echo` or BusyBox `echo` directly.

| Case | Tool | Median (µs) | IQR (µs) | vs GNU `echo` |
|---|---|---:|---:|---:|
| `echo -n hello` | BusyBox `echo` | 346 | 324–393 | 1.3× faster |
| `echo -n hello` | GNU `echo` | 439 | 414–478 | 1.0× |
| `echo -n hello` | `bkit` handover | 589 | 556–660 | 1.3× slower (loss) |
| `BLOOD_TOOLS_OFF=1 echo hello world` | `bkit` disabled | 587 | 550–667 | 1.4× slower (loss) |

## Method

- **Host:** Linux x86-64 VM (AMD EPYC, 4 vCPU, Ubuntu 24.04, kernel 7.0.0), pinned to one core with `taskset -c 0`.
- **Tools:** Blood `0.0.22`, Ubuntu clang `18.1.3`, GNU coreutils `9.4` (`/usr/bin/echo`), BusyBox `1.36.1` (`/usr/bin/busybox echo`).
- **Builds:** `example` (`becho.main`) built with `kit/build.sh` (static musl, full LTO, no block cache, no crash reporter, baseline Blood AVX2 startup gate), `KEEP_CACHE=1 kit/build.sh`, and plain `blood build`.
- **Verification:** Before timing, every candidate was checked for exit code `0`, empty `stderr`, and exact `stdout` bytes (`b"hello world\n"` for plain calls and `b"hello"` for `-n`). `strace -f -qq -e trace=execve` confirmed `0` `/usr/bin/echo` execs for `bkit` plain calls and `1` exec for both `-n` handover and `BLOOD_TOOLS_OFF=1`.
- **Timing:** Inline `uv run --no-project python` running 30 warmup calls per case followed by 1,500 interleaved single-call rounds with rotating case order (`os.posix_spawn` + `os.waitpid`, `stdout` and `stderr` redirected to `/dev/null`, timed with `time.perf_counter_ns()`). Table values are rounded medians and interquartile ranges (25th–75th percentile).
