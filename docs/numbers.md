# Numbers

The static Linux example shrank from 182,312 to 169,128 bytes (7.2%). Both builds used Blood 0.0.22, clang and lld 18.1.3, musl 1.2.4 and full LTO. The previous build is commit `0312cf3`.

Median microseconds per call, including startup and exit. Lower is faster.

| Arguments | Previous | bkit | GNU 9.4 | BusyBox 1.36.1 | Toybox 0.8.9 |
|---|---:|---:|---:|---:|---:|
| None | 129.8 | 118.0 | 338.1 | 246.0 | 489.3 |
| `hello world` | 136.1 | 117.9 | 339.2 | 255.3 | 502.7 |
| 128 copies of `hello world`, each one argument | 198.4 | 192.0 | 354.4 | 254.0 | 509.0 |
| One argument of 32,768 x characters | 221.4 | 232.5 | 365.5 | 280.1 | 545.5 |
| `-n hello world` | 461.5 | 122.0 | 317.3 | 247.4 | 476.8 |
| `-e 'hello\tworld'` | 462.8 | 456.3 | 324.7 | 245.7 | 470.3 |

The example now handles a single `-n` itself. For `-e` it still runs GNU echo, which costs more than calling GNU or BusyBox directly. The 32 KiB argument was slower than before. Times varied between batches, so small differences may be noise.

On one CPU of an AMD EPYC Linux VM, each command first had to match GNU echo's output, error stream and successful exit status. Timed calls used `posix_spawn` and `waitpid`, with stdout sent to `/dev/null` and only `PATH=/usr/bin:/bin` and `LC_ALL=C` in the environment. BusyBox and Toybox ran their echo applets. No shell builtins were timed. After one warmup batch, each row used 15 batches of 200 calls per program, shuffling program order each time. The table shows the median of the batch averages.
