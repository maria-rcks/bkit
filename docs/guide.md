# bkit in detail

The common base of a family of command line tools written in [Blood](https://blood-lang.org). Each of them replaces a well-known program, starts faster, and hands every call it doesn't cover to the original.

bkit holds the two things they all need:

- **Becoming the original.** The process turns into the original program, with the same words, folder, environment and open files. `BLOOD_TOOLS_OFF=1` sends every call there.
- **Builds that start fast.** One script links a small static Linux binary, another builds for Apple silicon.

The [example](../example) handles plain words and a single leading `-n`. If the next word starts with a dash, it leaves the whole call to the original. [Startup and size measurements](numbers.md)

## Use it in a tool

```sh
./copy.sh ../mytool            # puts the kit into ../mytool/kit
./copy.sh --check ../mytool    # is that copy still the released one?
```

A copy keeps every tool's repository complete: it builds without network access. List the folder in `workspace.blood`, next to your tool:

```
Workspace {
    members: [".", "kit"]
    toolchain: "0.0.22"
}
```

and name it in the tool's `package.blood`:

```
deps: [Dep { name: "bkit", allow_ffi: true }]
```

Then build with `kit/build.sh ./mytool . mytool.main`. [example/](../example) is a complete tool in 23 lines.

The library alone also works as a Git dependency: `source: .Git { url: "...", tag: "v0.1.0", path: "kit" }`, with `caps: [.Env, .Fs, .Process, .Stdio]`.

## The rules for handing over

1. **Decide before you read or write anything.** After that the original can't start fresh.
2. When in doubt, hand over. The original's answer and its error messages are always right.
3. Hand over when `streams_open` is false. With standard output closed, the next file you open would receive your output.
4. Never install two copies of a tool into the folders `Original.new` searches. A tool recognises itself there, but not a second copy.

## What the Linux build does

| Step | Why |
|---|---|
| static, on musl, with full LTO | no loader and no relocation, so far fewer page faults |
| no block cache | Blood's allocator otherwise reads `/proc/self/environ` and maps 2 MiB at every start |
| no crash reporter | it costs seven system calls per start. A crash still ends the program, but prints no trace |
| `start.c` runs first | the binary needs AVX2. On a processor without it, the original runs |

Set `KEEP_CACHE=1` for a tool with threads, because musl's allocator is slow there. musl also words some errors differently from glibc, knows only the C and UTF-8 locales, and ignores `nsswitch.conf` when it looks up host names. A tool that needs host names should be built with plain `blood build`.

The Linux build sets the initialized and no-cache bits when the runtime reads its flags. This lets LLVM remove the environment probe and keeps the other bits intact. The build stops if it cannot find that read. It also reduces function alignment from 64 to 16 bytes and lets lld fold identical functions where their addresses do not matter.

You need Blood 0.0.22, clang 16 or newer, lld, and musl's development files (`musl-tools` on Debian and Ubuntu). A Mac needs only clang.

## Test

`./test.sh` builds the example and checks all of the above on Linux. Run it on a machine you can throw away: it puts a program into `/usr/local/bin` for a moment.
