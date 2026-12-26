<picture>
  <source media="(prefers-color-scheme: dark)" srcset="logo/wordmark-dark.svg">
  <img src="logo/wordmark-light.svg" alt="bkit" height="56">
</picture>

What the Blood tools have in common, written in [Blood](https://blood-lang.org): a program that starts fast, and hands every call it doesn't cover to the original.

## How much faster

<picture>
  <source media="(prefers-color-scheme: dark)" srcset="docs/numbers-dark.svg">
  <img src="docs/numbers-light.svg" alt="Interleaved median latency per call of echo on Linux x86-64: plain call bkit 182 µs, BusyBox echo 324 µs, GNU echo 433 µs, plain blood build 472 µs; handover to original (-n) BusyBox echo 346 µs, GNU echo 439 µs, bkit handover 589 µs." width="760">
</picture>

Interleaved medians (1,500 single-call rounds, pinned to one core, checked outputs) for the `example` `echo` tool on a Linux x86-64 VM. Answering a plain call natively takes **182 µs** (2.4× faster than GNU `echo` at 433 µs, 1.8× faster than BusyBox `echo` at 324 µs, and 2.6× faster than plain `blood build` at 472 µs).

Handing a call over is a loss: `-n` takes **589 µs** (1.3× slower than GNU `echo` at 439 µs, 1.7× slower than BusyBox `echo` at 346 µs), and `BLOOD_TOOLS_OFF=1` takes **587 µs**, so a tool has to answer its common calls itself. [All numbers and method](docs/numbers.md)

## Build

```sh
./copy.sh ../mytool                          # puts the kit into your project
cd ../mytool && kit/build.sh ./mytool . mytool.main
```

[example/](example) is a complete tool in 25 lines.

[In detail](docs/guide.md)

## License

MIT, see [LICENSE](LICENSE). A binary built with the kit also contains Blood's runtime, and on Linux musl. Ship [kit/licenses](kit/licenses) with it.
