<picture>
  <source media="(prefers-color-scheme: dark)" srcset="logo/wordmark-dark.svg">
  <img src="logo/wordmark-light.svg" alt="bkit" height="56">
</picture>

What the Blood tools have in common, written in [Blood](https://blood-lang.org): a program that starts fast, and hands every call it doesn't cover to the original.

## How much faster

<picture>
  <source media="(prefers-color-scheme: dark)" srcset="docs/numbers-dark.svg">
  <img src="docs/numbers-light.svg" alt="One call of echo: bkit 118 µs, GNU echo 339 µs." width="760">
</picture>

On a virtual machine, the example runs `echo hello world` in 118 µs. It handles `-n` itself in 122 µs. A call with `-e` goes to GNU echo and takes 456 µs. [All numbers](docs/numbers.md)

## Build

```sh
./copy.sh ../mytool                          # puts the kit into your project
cd ../mytool && kit/build.sh ./mytool . mytool.main
```

[example/](example) is a complete tool in 23 lines.

[In detail](docs/guide.md)

## License

MIT, see [LICENSE](LICENSE). A binary built with the kit also contains Blood's runtime, and on Linux musl. Ship [kit/licenses](kit/licenses) with it.
