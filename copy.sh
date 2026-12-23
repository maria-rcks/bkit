#!/bin/bash
# Put the kit into a tool's repository, or check that its copy is still the released one.
#   ./copy.sh REPOSITORY            replaces REPOSITORY/kit
#   ./copy.sh --check REPOSITORY    compares it with the tag its VERSION names; prints what differs
set -eu
here=$(cd "$(dirname "$0")" && pwd); check=; [ "${1:-}" != --check ] || { check=1; shift; }
[ $# -eq 1 ] && [ -d "$1" ] || { sed -n 3,4p "$0" >&2; exit 2; }
to=$1/kit
if [ -n "$check" ]; then
  v=v$(cat "$to/VERSION"); w=$(mktemp -d); trap 'rm -rf "$w"' EXIT
  git -C "$here" archive "$v" kit | tar x -C "$w"; diff -r "$w/kit" "$to" && echo "kit $v, unchanged"; exit
fi
if [ -e "$to" ] && [ ! -f "$to/VERSION" ]; then echo "$to is not a copy of the kit" >&2; exit 1; fi
v=v$(cat "$here/kit/VERSION")
git -C "$here" diff --quiet "$v" -- kit || { echo "the kit has changed since $v; raise kit/VERSION and tag it first" >&2; exit 1; }
rm -rf "$to"; cp -r "$here/kit" "$to"; echo "kit $v copied to $to"
