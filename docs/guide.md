# bkit in detail

The common base of a family of command line tools written in [Blood](https://blood-lang.org). Each of them replaces a well-known program, starts faster, and hands every call it doesn't cover to the original.

bkit holds the two things they all need:

- **Becoming the original.** The process turns into the original program, with the same words, folder, environment and open files. `BLOOD_TOOLS_OFF=1` sends every call there.
- **Builds that start fast.** One script links a small static Linux binary, another builds for Apple silicon.

The [benchmark published December 26, 2026](numbers.md) reported a 182 µs median for a native call, 589 µs for handover and 587 µs with replacements disabled. Both fallback cases were slower than GNU `echo`. The measurements predate the startup and lookup changes on `main`.

## Use it in a tool

The kit on `main` has changed since [v0.1.0](https://github.com/maria-rcks/bkit/tree/v0.1.0), although `kit/VERSION` still says `0.1.0`. The copy command refuses to replace a destination when the source differs from its tag. To try current `main`, build the [example](../example/main.blood) in this checkout with `kit/build.sh ./echo example becho.main`.

For a project without a `kit` directory, run these commands from the bkit repository to extract and verify the published release. Its [workspace](https://github.com/maria-rcks/bkit/blob/v0.1.0/workspace.blood) pins Blood 0.0.19.

```sh
mkdir ../mytool/kit &&
  git archive v0.1.0:kit | tar -x -C ../mytool/kit &&
  ./copy.sh --check ../mytool
```

When the source kit matches its release tag, the current `./copy.sh ../mytool` stages the tagged files beside the destination and replaces the entire kit, including local edits. Untracked source files stay in the checkout. If the final rename fails, the script restores the previous kit or prints its backup path if restoration fails. Run `./test.sh --copy` to check this in a disposable repository.

A copy keeps every tool's repository complete: it builds without network access. List the folder in `workspace.blood`, next to your tool:

```
Workspace {
    members: [".", "kit"]
    toolchain: "0.0.19"
}
```

and name it in the tool's `package.blood`:

```
deps: [Dep { name: "bkit", allow_ffi: true }]
```

Then build with `kit/build.sh ./mytool . mytool.main`.

The library alone also works as a Git dependency: `source: .Git { url: "...", tag: "v0.1.0", path: "kit" }`, with `caps: [.Env, .Fs, .Process, .Stdio]`.

Changes on main reach the example on rebuild. For a vendored tool, run `copy.sh` from the release tag containing the fix and rebuild the tool. For a Git dependency, update the tag and lockfile before rebuilding. The self-reference fix below is newer than `v0.1.0`.

The bos build fetches bkit for its source inventory. Commands with their own startup and fallback code need the change in their own repositories. Fetching a newer bkit alone leaves those binaries unchanged.

## The rules for handing over

1. **Decide before you read or write anything.** After that the original can't start fresh.
2. When in doubt, hand over. The original's answer and its error messages are always right.
3. Hand over when `streams_open` is false. With standard output closed, the next file you open would receive your output.
4. The library and Linux startup gate skip hard links, symlinks to the running binary and readable byte-for-byte copies. Only regular files of the same size need a content comparison. Keep different builds of a replacement out of the search folders. Different builds and unreadable copies can still hand a call back to each other.

If the absolute override names the running tool, even through a symlink or hard link, `Original.path` skips it and searches the usual folders. A missing or inaccessible absolute override still fails with status 126.

## What the Linux build on main does

| Step | Why |
|---|---|
| static, on musl, with full LTO | no loader and no relocation, so far fewer page faults |
| no block cache | Blood's allocator otherwise reads `/proc/self/environ` and maps 2 MiB at every start |
| no crash reporter | it costs seven system calls per start. A crash still ends the program, but prints no trace |
| `start/start.blood` + `start.c` run first | the binary needs AVX2. On a processor without it, the original runs |

Set `KEEP_CACHE=1` for a tool with threads, because musl's allocator is slow there. musl also words some errors differently from glibc, knows only the C and UTF-8 locales, and ignores `nsswitch.conf` when it looks up host names. A tool that needs host names should be built with plain `blood build`.

The script sets the cache flags in the first word of Blood's thread state. It stops if the layout or flags change.

You need Blood 0.0.22 or 0.0.23, clang 16 or newer, lld, and musl's development files (`musl-tools` on Debian and Ubuntu). A Mac needs only clang.

The example workspace pins Blood 0.0.22. To use a local 0.0.23 compiler, run `BLOOD_TOOLCHAIN=local kit/build.sh ./echo example becho.main`.

## Test

Run `./test.sh` as a regular user on Linux with the build prerequisites and `strace` available. With a local Blood 0.0.23 compiler, use `BLOOD_TOOLCHAIN=local ./test.sh`. The script builds a temporary copy under `$TMPDIR` (default `/tmp`). For the self-reference check, the copy searches only its working directory, which contains the test binary. Nothing is installed. The script removes its temporary directory on exit.
