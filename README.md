[![BloodPkg](https://bloodpkg.org/badge/maria-rcks/bkit.svg)](https://bloodpkg.org/pkg/maria-rcks/bkit/)

<picture>
  <source media="(prefers-color-scheme: dark)" srcset="logo/wordmark-dark.svg">
  <img src="logo/wordmark-light.svg" alt="bkit" height="56">
</picture>

What the Blood tools have in common, written in [Blood](https://blood-lang.org): a program that starts fast, and hands every call it doesn't cover to the original.

The [echo example](example/main.blood) now handles short `-n` calls directly. See the [matched Linux measurements](docs/numbers.md#native-newline-suppression) for the change in startup time and the remaining handover cost.

## Echo benchmark published December 26, 2026

These [published results](https://github.com/maria-rcks/bkit/blob/612553bc90e7565343043e547c6d10d189a02dc2/docs/numbers.md) predate changes to Linux startup and original lookup. They do not measure current `main`.

<picture>
  <source media="(prefers-color-scheme: dark)" srcset="docs/numbers-dark.svg">
  <img src="docs/numbers-light.svg" alt="Interleaved median latency per call of echo on Linux x86-64: plain call bkit 182 µs, BusyBox echo 324 µs, GNU echo 433 µs, plain blood build 472 µs; handover to original (-n) BusyBox echo 346 µs, GNU echo 439 µs, bkit handover 589 µs." width="760">
</picture>

In 1,500 interleaved rounds on one core of a Linux x86-64 VM, the example answered a plain call in **182 µs** at the median (2.4× faster than GNU `echo` at 433 µs, 1.8× faster than BusyBox `echo` at 324 µs, and 2.6× faster than plain `blood build` at 472 µs).

Handover cost time. With `-n`, the median was **589 µs** (1.3× slower than GNU `echo` at 439 µs and 1.7× slower than BusyBox `echo` at 346 µs). With `BLOOD_TOOLS_OFF=1`, it was **587 µs**. [All numbers and method](docs/numbers.md)

## Build the example on main

```sh
kit/build.sh ./echo example becho.main
```

The [example](example/main.blood) builds directly from this checkout. The kit has changed since [v0.1.0](https://github.com/maria-rcks/bkit/tree/v0.1.0), so `./copy.sh ../mytool` refuses to install it from current `main`. See the [guide](docs/guide.md) for build prerequisites and release instructions.

## License

MIT, see [LICENSE](LICENSE). A binary built with the kit also contains Blood's runtime, and on Linux musl. Ship [kit/licenses](kit/licenses) with it.
