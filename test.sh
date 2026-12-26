#!/bin/bash
# Build and test the example in a private directory. Needs kit/build.sh prerequisites and strace.
set -u
export TMPDIR="$(realpath -e "${TMPDIR:-/tmp}")"
[ -n "$TMPDIR" ] || exit 1
cd "$(dirname "$0")" || exit
t=$(mktemp -d) || exit 1
trap 'rm -rf "$t"' EXIT
mkdir "$t/src" && cp -r kit example workspace.blood "$t/src/" && cd "$t/src" || exit 1
unset BLOOD_ECHO_ORIGINAL BLOOD_TOOLS_OFF POSIXLY_CORRECT
bad=0
is() { if [ "$2" = "$3" ]; then echo "ok    $1"; else echo "FAIL  $1"; printf '  want %q\n  got  %q\n' "$3" "$2"; bad=1; fi; }
(kit/build.sh "$t/echo" example becho.main 2>&1; KEEP_CACHE=1 QUICK=1 kit/build.sh "$t/cached" example becho.main 2>&1) | grep -v "^warning\|emit-ir"
[ -x "$t/echo" ] && [ -x "$t/cached" ] || { echo "FAIL  the build"; exit 1; }
e=$t/echo; o=/usr/bin/echo; odd=$'a\xff\n '
ran() { strace -f -qq -e trace=execve -e signal=none -o "$t/log" "$@" > "$t/out" 2>&1; grep -c '"/usr/bin/echo"' "$t/log"; }
is "answers a plain call itself" "$(ran "$e" a "b  c"; cat "$t/out")" "0
a b  c"
is "becomes the original for the rest" "$(ran "$e" -e 'a\tb'; cat "$t/out")" "1
$(printf 'a\tb')"
is "passes every byte on" "$("$e" -n "$odd" "" x | od -c)" "$("$o" -n "$odd" "" x | od -c)"
is "keeps the name it was started under" "$(bash -c 'exec -a some/name "$1" --versio' _ "$e" 2>&1 | head -1)" "$(bash -c 'exec -a some/name "$1" --versio' _ "$o" 2>&1 | head -1)"
is "BLOOD_TOOLS_OFF=1 turns it off" "$(BLOOD_TOOLS_OFF=1 ran "$e" a)" 1
is "BLOOD_TOOLS_OFF=0 doesn't" "$(BLOOD_TOOLS_OFF=0 ran "$e" a)" 0
is "a closed output is the original's" "$(ran bash -c '"$1" a >&-' _ "$e")" 1
is "the variable picks the original" "$(BLOOD_ECHO_ORIGINAL=/usr/bin/printf "$e" -- %s x)" x
ln "$e" "$t/alias"
is "an override naming this binary falls through to the original" "$(BLOOD_ECHO_ORIGINAL="$t/alias" timeout 5 "$e" -n x; echo $?)" x0
is "a relative path in the variable is ignored" "$(BLOOD_ECHO_ORIGINAL=printf "$e" -n x)" x
is "an original that can't run" "$(BLOOD_ECHO_ORIGINAL=/etc/passwd "$e" -n x 2>&1; echo $?)" "echo: cannot run /etc/passwd: Permission denied
126"
is "same status" "$("$e" --help > /dev/full 2>&1; echo $?)" "$("$o" --help > /dev/full 2>&1; echo $?)"
is "the build with threads works too" "$("$t/cached" a; "$t/cached" -n b)" "a
b"
# Search only the private working directory, where the sole candidate is the running binary.
sed -i 's/Original.new("echo", "BLOOD_ECHO_ORIGINAL")/Original { name: "bkit-echo", variable: "BLOOD_ECHO_ORIGINAL", folders: ["."] }/' example/main.blood || exit 1
QUICK=1 kit/build.sh "$t/bkit-echo" example becho.main 2>&1 | grep -v "^warning\|emit-ir"
[ -x "$t/bkit-echo" ] || exit 1
is "never starts itself" "$(cd "$t" && timeout 5 ./bkit-echo -n x 2>&1; echo $?)" "bkit-echo: the original bkit-echo was not found; set BLOOD_ECHO_ORIGINAL to its absolute path
127"
if command -v qemu-x86_64 > /dev/null; then # what a processor without AVX2 does
  is "an old processor gets the original" "$(qemu-x86_64 -cpu Nehalem -strace "$e" a 2>&1 | grep -c 'execve("/usr/bin/echo"')" 1
fi
exit $bad
