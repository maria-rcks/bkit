#!/bin/bash
# Build and test the example in a private directory. Needs kit/build.sh prerequisites and strace.
set -u
export TMPDIR="$(realpath -e "${TMPDIR:-/tmp}")"
[ -n "$TMPDIR" ] || exit 1
unset CDPATH
case $0 in */*) cd -P -- "${0%/*}/" || exit ;; esac
t=$(mktemp -d) || exit 1
trap 'rm -rf "$t"' EXIT
# Exercise releases in a disposable repository, independent of the checkout's tags and build tools.
(
  set -e
  unset GIT_DIR GIT_WORK_TREE GIT_COMMON_DIR GIT_INDEX_FILE GIT_OBJECT_DIRECTORY
  t=$t/copying; mkdir "$t"  # the checks below use some of the same names
  export HOME="$t" GIT_CONFIG_NOSYSTEM=1 GIT_CONFIG_GLOBAL=/dev/null
  mkdir "$t/release" "$t/tool repo" "$t/bin"
  cp copy.sh "$t/release/"
  mkdir "$t/release/kit"
  cp kit/package.blood kit/build.sh kit/build-mac.sh "$t/release/kit/"
  echo 0.0.0-test > "$t/release/kit/VERSION"
  cd "$t/release"
  git init -q
  echo '# $Format:%H$' >> kit/build.sh
  ln -s build.sh kit/link
  git add kit
  git -c user.name=fixture -c user.email=fixture@example.invalid commit -qm fixture
  git tag v0.0.0-test
  dest="$t/tool repo"
  echo untracked > kit/local
  ./copy.sh "$dest"
  ./copy.sh --check "$dest"
  [ ! -e "$dest/kit/local" ]

  # A checkout can have the same manifest as a vendored kit.
  for marker in .git/HEAD .git example/.git/HEAD vendor/sub/.git example/.hg/dirstate vendor/sub/.svn/wc.db; do
    if [[ $marker = */* ]]; then mkdir -p "$dest/kit/${marker%/*}"; fi
    echo keep > "$dest/kit/$marker"
    if ./copy.sh --check "$dest" >/dev/null; then exit 1; fi
    if ./copy.sh "$dest" 2>/dev/null; then exit 1; fi
    [ "$(cat "$dest/kit/$marker")" = keep ]
    rm "$dest/kit/$marker"
    if [ "${marker##*/}" != .git ]; then rmdir "$dest/kit/${marker%/*}"; fi
  done
  # A linked Jujutsu workspace can have a repository pointer and no .git.
  sub="$dest/kit/vendor/sub"
  mkdir -p "$sub/.jj/working_copy"
  echo state > "$sub/.jj/working_copy/tree_state"
  echo ../dummy > "$sub/.jj/repo"
  echo keep > "$sub/local"
  if ./copy.sh "$dest" 2>/dev/null; then exit 1; fi
  [ "$(cat "$sub/.jj/working_copy/tree_state")" = state ]
  [ "$(cat "$sub/.jj/repo")" = ../dummy ]
  [ "$(cat "$sub/local")" = keep ]
  rm -r "$sub/.jj"
  # A bare repository has no .git entry and may hold the only copy of a commit.
  bare="$sub/local repo"
  git init -q --bare "$bare"
  tree=$(git -C "$bare" mktree </dev/null)
  tip=$(git -C "$bare" -c user.name=fixture -c user.email=fixture@example.invalid commit-tree "$tree" -m local)
  git -C "$bare" update-ref refs/heads/local "$tip"
  if ./copy.sh "$dest" 2>/dev/null; then exit 1; fi
  [ "$(git -C "$bare" rev-parse 'refs/heads/local^{commit}')" = "$tip" ]
  # Git also accepts a symbolic link to a ref in place of a HEAD file.
  mv "$bare/HEAD" "$t/saved-head"
  ln -s refs/heads/local "$bare/HEAD"
  [ "$(git -C "$bare" symbolic-ref HEAD)" = refs/heads/local ]
  if ./copy.sh "$dest" 2>/dev/null; then exit 1; fi
  [ "$(git -C "$bare" rev-parse 'HEAD^{commit}')" = "$tip" ]
  rm "$bare/HEAD"
  mv "$t/saved-head" "$bare/HEAD"
  # Either the branch names or the objects may exist only inside the kit.
  for storage in refs objects; do
    mv "$bare/$storage" "$t/$storage"
    ln -s "$t/$storage" "$bare/$storage"
    if ./copy.sh "$dest" 2>/dev/null; then exit 1; fi
    [ "$(git -C "$bare" rev-parse 'refs/heads/local^{commit}')" = "$tip" ]
    rm "$bare/$storage"
    mv "$t/$storage" "$bare/$storage"
  done
  mv "$bare" "$t/bare"
  git -C "$t/bare" symbolic-ref HEAD refs/heads/local
  git -C "$t/bare" pack-refs --all
  [ ! -e "$t/bare/refs/heads/local" ]
  ln -s "$t/bare" "$bare"
  cp "$t/bare/HEAD" "$sub/HEAD"
  ln -s "$t/bare/objects" "$sub/objects"
  ln -s "$t/bare/refs" "$sub/refs"
  # Both directories are linked, but the only branch tip is still local.
  mv "$t/bare/packed-refs" "$sub/packed-refs"
  [ "$(git --git-dir="$sub" rev-parse 'HEAD^{commit}')" = "$tip" ]
  if ./copy.sh "$dest" 2>/dev/null; then exit 1; fi
  [ "$(git --git-dir="$sub" rev-parse 'HEAD^{commit}')" = "$tip" ]
  mv "$sub/packed-refs" "$t/bare/packed-refs"
  # A detached HEAD can be the only reference to a commit.
  detached=$(git -C "$t/bare" -c user.name=fixture -c user.email=fixture@example.invalid commit-tree "$tree" -m detached)
  git --git-dir="$sub" update-ref --no-deref HEAD "$detached"
  [ -z "$(git --git-dir="$sub" for-each-ref)" ]
  for suffix in '' $'\r' '  ' $'\t' $' \t '; do
    printf '%s%s\n' "$detached" "$suffix" > "$sub/HEAD"
    [ "$(git --git-dir="$sub" rev-parse 'HEAD^{commit}')" = "$detached" ]
    if ./copy.sh "$dest" 2>/dev/null; then exit 1; fi
    [ "$(git --git-dir="$sub" rev-parse 'HEAD^{commit}')" = "$detached" ]
  done
  cp "$t/bare/HEAD" "$sub/HEAD"
  # Switching back to a branch can leave the previous tip only in the local reflog.
  git --git-dir="$sub" update-ref refs/heads/local "$tip"
  git --git-dir="$sub" -c user.name=fixture -c user.email=fixture@example.invalid \
    update-ref --create-reflog --no-deref HEAD "$detached"
  git --git-dir="$sub" -c user.name=fixture -c user.email=fixture@example.invalid \
    symbolic-ref -m switch HEAD refs/heads/local
  [ "$(git --git-dir="$sub" rev-parse 'HEAD@{1}^{commit}')" = "$detached" ]
  if ./copy.sh "$dest" 2>/dev/null; then exit 1; fi
  [ "$(git --git-dir="$sub" rev-parse 'HEAD@{1}^{commit}')" = "$detached" ]
  mv "$sub/logs" "$t/saved-logs"
  # Each ref can have its own recovery point without logs/HEAD.
  for ref in refs/heads/topic refs/stash refs/remotes/origin/main; do
    for revision in "$detached" "$tip"; do
      git --git-dir="$sub" -c user.name=fixture -c user.email=fixture@example.invalid \
        update-ref --create-reflog "$ref" "$revision"
    done
    [ ! -e "$sub/logs/HEAD" ]
    [ "$(git --git-dir="$sub" rev-parse "$ref@{1}^{commit}")" = "$detached" ]
    if ./copy.sh "$dest" 2>/dev/null; then exit 1; fi
    [ "$(git --git-dir="$sub" rev-parse "$ref@{1}^{commit}")" = "$detached" ]
    mv "$sub/logs/$ref" "$t/${ref##*/}"
    ln -s "$t/${ref##*/}" "$sub/logs/$ref"
  done
  touch "$sub/logs/refs/empty"
  echo ordinary > "$sub/logs/notes"
  ln -s "$t/saved-logs" "$sub/logs/refs/heads/external"
  ln -s "$t/saved-logs/HEAD" "$sub/logs/HEAD"
  echo ordinary > "$dest/kit/HEAD"
  echo ordinary > "$dest/kit/vendor/HEAD"
  mkdir "$dest/kit/vendor/objects"
  ln -s "$t/bare/refs" "$dest/kit/vendor/refs"
  mkdir "$dest/kit/objects" "$dest/kit/refs"
  mkdir "$dest/kit/example/objects" "$dest/kit/example/refs"
  ln -s "$t/bare/HEAD" "$dest/kit/example/HEAD"
  ./copy.sh "$dest"
  [ "$(git -C "$t/bare" rev-parse 'refs/heads/local^{commit}')" = "$tip" ]
  [ ! -e "$sub/local" ]
  ./copy.sh --check "$dest"

  # An unreadable subtree cannot be cleared for replacement.
  mkdir "$dest/kit/private"
  echo keep > "$dest/kit/private/local"
  chmod 000 "$dest/kit/private"
  rc=0
  if [ ! -r "$dest/kit/private" ]; then
    ./copy.sh "$dest" 2>/dev/null || rc=$?
    [ "$rc" -ne 0 ] || exit 1
  fi
  chmod 700 "$dest/kit/private"
  [ "$(cat "$dest/kit/private/local")" = keep ]
  # A symlink to a checkout outside the kit must not block an ordinary update.
  mkdir "$t/outside"
  echo keep > "$t/outside/.git"
  mkdir "$t/outside/.hg" "$t/outside/.svn" "$t/outside/.jj"
  ln -s "$t/outside" "$dest/kit/external"
  # Only directories with these names are checkout metadata.
  touch "$dest/kit/.hg" "$dest/kit/.svn" "$dest/kit/.jj"
  ./copy.sh "$dest"
  [ "$(cat "$t/outside/.git")" = keep ]
  ./copy.sh --check "$dest"

  # Git can normalize CRLF to the tagged LF bytes during a working-tree diff.
  git show HEAD:kit/build.sh | awk '{ printf "%s\r\n", $0 }' > kit/build.sh
  echo keep > "$dest/kit/previous"
  for setting in autocrlf attributes; do
    if [ "$setting" = autocrlf ]; then
      git config core.autocrlf input
    else
      git config --unset core.autocrlf
      echo 'kit/build.sh text' > .gitattributes
    fi
    if ./copy.sh "$dest" 2>/dev/null; then exit 1; fi
    [ "$(cat "$dest/kit/previous")" = keep ]
  done
  rm .gitattributes "$dest/kit/previous"
  ./copy.sh --check "$dest"
  git show HEAD:kit/build.sh > kit/build.sh

  # A regular file containing the link text is not the tagged symlink.
  for links in false true; do
    git config core.symlinks "$links"
    echo keep > "$dest/kit/previous"
    rm kit/link
    printf build.sh > kit/link
    if ./copy.sh "$dest" 2>/dev/null; then exit 1; fi
    [ "$(cat "$dest/kit/previous")" = keep ]
    rm kit/link
    ln -s build.sh kit/link
    ./copy.sh "$dest"
    [ "$(readlink "$dest/kit/link")" = build.sh ]
    ./copy.sh --check "$dest"
  done

  # A local replacement commit must not redefine the release for either command.
  (
    unset GIT_REPLACE_REF_BASE GIT_NO_REPLACE_OBJECTS
    cp -R "$t/release" "$t/replaced"
    cd "$t/replaced"
    echo '# untagged' >> kit/build.sh
    git add kit/build.sh
    git -c user.name=fixture -c user.email=fixture@example.invalid commit -qm untagged
    git replace "$(git rev-parse v0.0.0-test)" HEAD
    git show-ref > "$t/refs"
    cp .git/index "$t/replaced-index"
    echo keep > "$dest/kit/previous"
    if ./copy.sh "$dest" 2>/dev/null; then exit 1; fi
    [ "$(cat "$dest/kit/previous")" = keep ]
    cmp .git/index "$t/replaced-index"
    rm "$dest/kit/previous"
    ./copy.sh --check "$dest"
    cp kit/build.sh "$dest/kit/build.sh"
    if ./copy.sh --check "$dest" >/dev/null; then exit 1; fi
    git --no-replace-objects restore --source=v0.0.0-test --staged --worktree -- kit
    ./copy.sh "$dest"
    cmp "$t/release/kit/build.sh" "$dest/kit/build.sh"
    git show-ref | cmp "$t/refs" -
  )

  # A clean working tree relative to the tag can still hide staged changes.
  for path in kit/build.sh kit/added; do
    echo '# staged' >> "$path"
    git add "$path"
    if [ "$path" = kit/added ]; then rm "$path"; else git show "HEAD:$path" > "$path"; fi
    echo keep > "$dest/kit/previous"
    cp .git/index "$t/staged-index"
    if ./copy.sh "$dest" 2>/dev/null; then exit 1; fi
    cmp .git/index "$t/staged-index"
    [ "$(cat "$dest/kit/previous")" = keep ]
    git restore --staged -- "$path"
  done
  ./copy.sh "$dest"
  ./copy.sh --check "$dest"

  # Local archive attributes must not redefine a release, even for --check.
  cp .git/index "$t/index"
  echo keep > "$dest/kit/previous"
  echo 'kit/build.sh export-ignore' > .git/info/attributes
  if ./copy.sh "$dest" 2>/dev/null; then exit 1; fi
  [ "$(cat "$dest/kit/previous")" = keep ]
  cmp kit/build.sh "$dest/kit/build.sh"
  mkdir "$t/partial"
  git archive HEAD kit | tar x -C "$t/partial"
  if ./copy.sh --check "$t/partial" >/dev/null 2>&1; then exit 1; fi
  echo 'kit/build.sh text eol=crlf' > .git/info/attributes
  if ./copy.sh "$dest" 2>/dev/null; then exit 1; fi
  [ "$(cat "$dest/kit/previous")" = keep ]
  echo 'kit/build.sh export-subst' > .git/info/attributes
  git archive HEAD kit | tar x -C "$t/partial"
  if ./copy.sh --check "$t/partial" >/dev/null 2>&1; then exit 1; fi
  ./copy.sh "$dest"
  cmp kit/build.sh "$dest/kit/build.sh"
  [ -x "$dest/kit/build.sh" ]
  ./copy.sh --check "$dest"
  cmp .git/index "$t/index"
  grep -qx 'kit/build.sh export-subst' .git/info/attributes
  rm .git/info/attributes

  # A consumer hook can export its repository and have a conflicting release tag.
  (
    cp -R "$dest" "$t/consumer"
    cd "$t/consumer"
    git init -q
    echo '# consumer version' >> kit/build.sh
    git add kit
    git -c user.name=fixture -c user.email=fixture@example.invalid commit -qm consumer
    git tag v0.0.0-test
    echo keep > unrelated
    git add unrelated
    cp .git/index "$t/consumer-index"
    cp "$t/release/.git/index" "$t/source-index"
    export GIT_DIR="$PWD/.git" GIT_WORK_TREE="$PWD" GIT_INDEX_FILE="$PWD/.git/index"
    if ../release/copy.sh --check . >/dev/null; then exit 1; fi
    ../release/copy.sh .
    cmp kit/build.sh ../release/kit/build.sh
    ../release/copy.sh --check .
    cmp .git/index "$t/consumer-index"
    cmp ../release/.git/index "$t/source-index"
    [ "$(cat unrelated)" = keep ]
  )

  # A trailing newline belongs to the directory name, including after resolving a link.
  (
    cd "$t"
    newline=$'tool\n'
    cp -R "$dest" tool
    cp -R "$dest" "$newline"
    ln -s "$newline" via
    cp -R release $'source\n'
    for path in "$newline" via; do
      echo stale > "$newline/kit/old"
      if release/copy.sh --check "$path" >/dev/null; then exit 1; fi
      echo keep > tool/kit/marker
      release/copy.sh "$path" >/dev/null
      [ "$(cat tool/kit/marker)" = keep ]
      [ ! -e "$newline/kit/old" ]
      release/copy.sh --check "$path"
      rm tool/kit/marker
    done
    $'source\n/copy.sh' --check "$newline"
  )

  # Resolve both the script and consumer from the caller's directory, even with CDPATH.
  (
    cd "$t"
    mkdir -p "decoy/release" "decoy/tool repo" "decoy/missing" "tool repo/child"
    ln -s "tool repo/child" linked
    export CDPATH="$t/decoy"
    echo keep > "tool repo/kit/previous"
    release/copy.sh "tool repo"
    [ ! -e "tool repo/kit/previous" ]
    release/copy.sh --check "tool repo"
    release/copy.sh linked/..
    release/copy.sh --check linked/..
    [ ! -e kit ]
    for option in '' --check; do
      rc=0
      release/copy.sh $option missing 2>/dev/null || rc=$?
      [ "$rc" = 2 ]
    done
    [ ! -e "decoy/tool repo/kit" ] && [ ! -e decoy/missing/kit ] || exit 1
  )

  # Local index hints must not hide source edits or be cleared by the check.
  git update-index --assume-unchanged kit/build.sh
  git ls-files -v -- kit > "$t/flags"
  echo keep > "$dest/kit/previous"
  echo '# local edit' >> kit/build.sh
  for ignore in false true; do
    git config core.ignoreStat "$ignore"
    if ./copy.sh "$dest" 2>/dev/null; then exit 1; fi
    [ "$(cat "$dest/kit/previous")" = keep ]
    git ls-files -v -- kit | cmp "$t/flags" -
  done
  git config --unset core.ignoreStat
  git show HEAD:kit/build.sh > kit/build.sh
  ./copy.sh "$dest"
  ./copy.sh --check "$dest"
  git ls-files -v -- kit | cmp "$t/flags" -
  git update-index --no-assume-unchanged kit/build.sh

  # A source checkout that ignores mode changes must still match the release.
  for mode in false true; do
    git config core.filemode "$mode"
    echo keep > "$dest/kit/previous"
    chmod -x kit/build.sh
    if ./copy.sh "$dest" 2>/dev/null; then exit 1; fi
    [ "$(cat "$dest/kit/previous")" = keep ]
    chmod +x kit/build.sh
    ./copy.sh "$dest"
    ./copy.sh --check "$dest"
  done

  # Neither mask should strip owner access or expose a private kit.
  for masks in 0133:0022 0022:0177 0077:0022 user:0077; do
    git config tar.umask "${masks%:*}"
    (
      umask "${masks#*:}"
      ./copy.sh "$dest"
      ./copy.sh --check "$dest"
    )
    [ -x "$dest/kit/build.sh" ] && [ -x "$dest/kit/build-mac.sh" ] || exit 1
    if [ "$masks" != 0133:0022 ]; then
      unexpected=$(find "$dest/kit" \( -type d ! -perm 700 -o -type f ! -perm 600 ! -perm 700 \) -print)
      [ -z "$unexpected" ]
    fi
  done
  git config --unset tar.umask

  # Equal bytes do not make a non-executable script or a link a released file.
  chmod -x "$dest/kit/build.sh"
  if ./copy.sh --check "$dest" >/dev/null; then exit 1; fi
  chmod +x "$dest/kit/build.sh"
  for name in build-mac.sh VERSION; do
    mv "$dest/kit/$name" "$dest/$name"
    ln -s "../$name" "$dest/kit/$name"
    if ./copy.sh --check "$dest" >/dev/null 2>&1; then exit 1; fi
    rm "$dest/kit/$name"
    mv "$dest/$name" "$dest/kit/$name"
  done
  ./copy.sh --check "$dest"
  echo keep > "$dest/kit/previous"
  if ./copy.sh --check "$dest" >/dev/null; then exit 1; fi

  # Fail during extraction, then during the final rename after moving the old kit aside.
  printf '#!/bin/sh\nexit 1\n' > "$t/bin/tar"
  chmod +x "$t/bin/tar"
  if PATH="$t/bin:$PATH" ./copy.sh "$dest"; then exit 1; fi
  [ "$(cat "$dest/kit/previous")" = keep ]
  rm "$t/bin/tar"
  cat > "$t/bin/mv" <<'SH'
#!/bin/sh
src=$1
[ "$src" != -n ] || src=$2
case "$src" in
  */.bkit.*/previous/kit|*/.bkit.*/previous) step=rollback ;;
  */.bkit.*/kit) step=install ;;
  *) exec /bin/mv "$@" ;;
esac
if [ "${step:-}" = install ] && [ "${race:-}" != install ]; then exit 1; fi
if [ -n "${race:-}" ] && [ "${step:-}" = "$race" ]; then
  mkdir "$target/kit" && echo competing > "$target/kit/owner" || exit 2
fi
exec /bin/mv "$@"
SH
  chmod +x "$t/bin/mv"
  if PATH="$t/bin:$PATH" ./copy.sh "$dest"; then exit 1; fi
  [ "$(cat "$dest/kit/previous")" = keep ]
  for step in install rollback; do
    rival="$t/race $step"
    cp -R "$dest" "$rival"
    if race=$step target="$rival" PATH="$t/bin:$PATH" ./copy.sh "$rival" 2>"$t/error"; then exit 1; fi
    [ "$(cat "$rival/kit/owner")" = competing ]
    [ ! -e "$rival/kit/kit" ] && [ ! -e "$rival/kit/previous" ] || exit 1
    backup=$(sed -n 's/^previous kit saved at //p' "$t/error")
    [ -n "$backup" ] && [ "$(cat "$backup/previous")" = keep ] || exit 1
  done
  ./copy.sh "$dest"
  ./copy.sh --check "$dest"

  mkdir -p "$t/other/kit"
  echo keep > "$t/other/kit/VERSION"
  if ./copy.sh "$t/other" 2>/dev/null; then exit 1; fi
  [ "$(cat "$t/other/kit/VERSION")" = keep ]
  # A package that depends on bkit is not a vendored copy of bkit.
  cp kit/VERSION "$t/other/kit/VERSION"
  cat > "$t/other/kit/package.blood" <<'BLOOD'
Package {
    name: "other"
    src: "."
    deps: [Dep {
        name: "bkit",
        source: .Path { path: "../../release/kit" },
        allow_ffi: true
    }]
}
BLOOD
  echo keep > "$t/other/kit/local"
  if ./copy.sh "$t/other" 2>/dev/null; then exit 1; fi
  [ "$(cat "$t/other/kit/local")" = keep ]
  echo "ok    copy a released kit and preserve the destination on failure"
)
if [ $? -ne 0 ]; then echo "FAIL  copy.sh"; exit 1; fi
[ "${1:-}" != --copy ] || exit 0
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
is "handles tabs without handover" "$(ran "$e" -e 'a\tb'; cat "$t/out")" "0
$(printf 'a\tb')"
is "named escapes and doubled backslashes stay native" "$(ran "$e" -e '\a\b\e\f\n\r\t\v\\' "" "$odd" '\\n' -n)" 0
"$o" -e '\a\b\e\f\n\r\t\v\\' "" "$odd" '\\n' -n > "$t/expected"
is "decoded bytes and separators match" "$(cmp "$t/expected" "$t/out"; echo $?)" 0
for operand in '\q' 'trailing\' '\8\9' '\Q\n\q' $'\\\xff'; do
  is "unknown and trailing escapes stay native" "$(ran "$e" -e 'a\tb' "$operand" end)" 0
  "$o" -e 'a\tb' "$operand" end > "$t/expected"
  is "literal backslashes preserve bytes and word boundaries" "$(cmp "$t/expected" "$t/out"; echo $?)" 0
done
for operand in '\x' '\xG' '\xf' '\x41' '\x41\c' '\q\x00' '\xFfa' '\\x41'; do
  is "hex escapes stay native" "$(ran "$e" -e 'a\tb' "$operand" 41)" 0
  "$o" -e 'a\tb' "$operand" 41 > "$t/expected"
  is "hex bytes and operand boundaries match" "$(cmp "$t/expected" "$t/out"; echo $?)" 0
done
for operand in '\0101' '\101' '\x00\101' '\x41\0101' '\0' '\1' '\400\0777' '\1011\01011' '\08\19' '\101\c'; do
  is "octal escapes stay native" "$(ran "$e" -e 'a\tb' "$operand" 23)" 0
  "$o" -e 'a\tb' "$operand" 23 > "$t/expected"
  is "octal bytes and operand boundaries match" "$(cmp "$t/expected" "$t/out"; echo $?)" 0
done
for first in -e -n; do
  if [ "$first" = -e ]; then second=-n; else second=-e; fi
  for operand in '\0101' '\101' '\x00\101' '\x41\0101' 'x\c' ''; do
    is "$first $second stays native" "$(ran "$e" "$first" "$second" 'a\tb' "$operand" end)" 0
    "$o" "$first" "$second" 'a\tb' "$operand" end > "$t/expected"
    is "separate options preserve exact bytes" "$(cmp "$t/expected" "$t/out"; echo $?)" 0
  done
  for extra in -n -e -E -nEe -eeEn; do
    is "$first $second $extra stays native" "$(ran "$e" "$first" "$second" "$extra" 'a\tb' '\x00' end)" 0
    "$o" "$first" "$second" "$extra" 'a\tb' '\x00' end > "$t/expected"
    is "last escape flag wins" "$(cmp "$t/expected" "$t/out"; echo $?)" 0
  done
  for extra in -z -enZ -n-e - -nEZ; do
    is "$extra starts the operands" "$(ran "$e" "$first" "$second" "$extra" 'a\tb' '\x00' end)" 0
    "$o" "$first" "$second" "$extra" 'a\tb' '\x00' end > "$t/expected"
    is "earlier flags still apply" "$(cmp "$t/expected" "$t/out"; echo $?)" 0
  done
  for extra in -- --help --version '--\x00' $'--\xff'; do
    is "$first $second with another word stays native" "$(ran "$e" "$first" "$second" "$extra" 'a\tb' '\x00' end)" 0
    "$o" "$first" "$second" "$extra" 'a\tb' '\x00' end > "$t/expected"
    is "earlier flags apply to double-dash operands" "$(cmp "$t/expected" "$t/out"; echo $?)" 0
  done
done
for operand in -- --- --help --version --versio; do
  is "$operand stops option parsing" "$(ran "$e" "$operand" -n)" 0
  "$o" "$operand" -n > "$t/expected"
  is "double dash and later flags print literally" "$(cmp "$t/expected" "$t/out"; echo $?)" 0
  is "configured $operand hands over" "$(BLOOD_ECHO_ORIGINAL="$o" ran "$e" "$operand" -n)" 1
done
is "bare double dash stays native" "$(ran "$e" --)" 0
"$o" -- > "$t/expected"
is "bare double dash includes the newline" "$(cmp "$t/expected" "$t/out"; echo $?)" 0
for operand in -Zen -eZn -enZ - -n-e; do
  is "$operand stays native" "$(ran "$e" "$operand" 'x\c' -n)" 0
  "$o" "$operand" 'x\c' -n > "$t/expected"
  is "invalid groups apply no flags" "$(cmp "$t/expected" "$t/out"; echo $?)" 0
  is "configured $operand hands over" "$(BLOOD_ECHO_ORIGINAL="$o" ran "$e" "$operand" x)" 1
done
is "prior -e decodes the first operand too" "$(ran "$e" -e '-nE\x00' -n '\t')" 0
"$o" -e '-nE\x00' -n '\t' > "$t/expected"
is "invalid group keeps prior escapes and newline" "$(cmp "$t/expected" "$t/out"; echo $?)" 0
is "literal -e stays native" "$(ran "$e" -e hello; cat "$t/out")" "0
hello"
is "literal -e stops parsing at the first operand" "$(ran "$e" -e "" "$odd" -n)" 0
is "literal -e preserves bytes and newline" "$(od -c < "$t/out")" "$("$o" -e "" "$odd" -n | od -c)"
for operand in 'x\cy' 'a\q\c' '\c\x41' '\\c' '\\\c'; do
  is "stop and escaped backslashes stay native" "$(ran "$e" -e 'a\tb' "" "$operand" end)" 0
  "$o" -e 'a\tb' "" "$operand" end > "$t/expected"
  is "stop preserves the exact prefix and spacing" "$(cmp "$t/expected" "$t/out"; echo $?)" 0
done
is "an immediate stop skips later numeric escapes" "$(ran "$e" -e '\c' '\101')" 0
is "an immediate stop writes nothing" "$(wc -c < "$t/out")" 0
is "repeated -e stays native" "$(ran "$e" -e -e hi)" 0
for option in --help --version; do
  is "$option alone goes to the original" "$(ran "$e" "$option")" 1
  # GNU help includes the full invocation name.
  bash -c 'exec -a "$1" "$2" "$3"' _ "$e" "$o" "$option" > "$t/expected"
  is "$option matches the original" "$(cmp "$t/expected" "$t/out"; echo $?)" 0
  is "option parsing stops at an empty operand" "$(ran "$e" -nEe "" "$option" -E '\t')" 0
  "$o" -nEe "" "$option" -E '\t' > "$t/expected"
  is "later options are literal" "$(cmp "$t/expected" "$t/out"; echo $?)" 0
done
for option in -ne -en; do
  for operand in 'x\c' '\x00' '' 'a\tb'; do
    is "$option stays native" "$(ran "$e" "$option" first "" "$operand" end -n)" 0
    "$o" "$option" first "" "$operand" end -n > "$t/expected"
    is "$option preserves words until a stop" "$(cmp "$t/expected" "$t/out"; echo $?)" 0
  done
  is "$option with -E stays native" "$(ran "$e" "$option" -E 'x\c')" 0
  "$o" "$option" -E 'x\c' > "$t/expected"
  is "$option with -E preserves backslashes" "$(cmp "$t/expected" "$t/out"; echo $?)" 0
  is "disabled $option hands over" "$(BLOOD_TOOLS_OFF=1 ran "$e" "$option" x)" 1
  is "configured $option hands over" "$(BLOOD_ECHO_ORIGINAL="$o" ran "$e" "$option" x)" 1
done
is "configured -e goes to the original" "$(BLOOD_ECHO_ORIGINAL="$o" ran "$e" -e x)" 1
is "disabled -e goes to the original" "$(BLOOD_TOOLS_OFF=1 ran "$e" -e x)" 1
is "POSIX -e goes to the original" "$(POSIXLY_CORRECT=1 ran "$e" -e x)" 1
is "closed output with -e goes to the original" "$(ran bash -c '"$1" -e x >&-' _ "$e")" 1
words=()
for ((i=0; i<128; i++)); do words+=("$i" "" "$odd" "a b"); done
BLOOD_TOOLS_OFF=1 "$e" "${words[@]}" > "$t/out" || exit 1
"$o" "${words[@]}" > "$t/expected" || exit 1
is "handover preserves long argument lists byte for byte" "$(cmp "$t/expected" "$t/out"; echo $?)" 0
printf -v group '%65536s' ''
group=${group// /n}
is "disabled long group hands over once" "$(BLOOD_TOOLS_OFF=1 ran "$e" "-$group" "" "$odd" "${words[@]}")" 1
"$o" "-$group" "" "$odd" "${words[@]}" > "$t/expected" || exit 1
is "handover preserves bytes after a long option" "$(cmp "$t/expected" "$t/out"; echo $?)" 0
is "handles repeated -n without handing over" "$(ran "$e" -n -n "$odd" "" x -e)" 0
is "preserves every byte without a newline" "$(od -c < "$t/out")" "$("$o" -n -n "$odd" "" x -e | od -c)"
is "bare -n writes nothing" "$(ran "$e" -n; wc -c < "$t/out")" "0
0"
is "repeated -n followed by -e stays native" "$(ran "$e" -n -n -e 'a\tb'; cat "$t/out")" "0
$(printf 'a\tb')"
is "disabled -n goes to the original" "$(BLOOD_TOOLS_OFF=1 ran "$e" -n x)" 1
is "POSIX -n goes to the original" "$(POSIXLY_CORRECT=1 ran "$e" -n x)" 1
is "closed output with -n goes to the original" "$(ran bash -c '"$1" -n x >&-' _ "$e")" 1
for length in 4095 4096 4097 8192 8193 24577; do
  printf -v word '%*s' "$length" ''
  word=${word// /a}
  right=${word//a/b}
  for layout in single no-newline split unequal trailing-empty leading-empty; do
    case "$layout" in
      single) plain=("$word") ;;
      no-newline) plain=(-n "$word") ;;
      split) plain=("${word:0:length/2}" "${right:length/2+1}") ;;
      unequal) plain=("${word:0:length-4}" bbb) ;;
      trailing-empty) plain=("${word:1}" "") ;;
      leading-empty) plain=("" "${right:1}") ;;
    esac
    is "plain $layout dispatch at $length bytes" "$(ran "$e" "${plain[@]}")" 0
    "$o" "${plain[@]}" > "$t/expected"
    is "plain $layout output at $length bytes" "$(cmp "$t/expected" "$t/out"; echo $?)" 0
    "$o" "${plain[@]}" > /dev/full 2>"$t/expected"
    expected=$?
    "$e" "${plain[@]}" > /dev/full 2>"$t/actual"
    is "plain $layout write failure status at $length bytes" "$?" "$expected"
    is "plain $layout write error at $length bytes" "$(cmp "$t/expected" "$t/actual"; echo $?)" 0
    if [[ $length -ge 4096 ]]; then
      # GNU can still emit later words or the newline after a failed flush.
      for nth in 1 2 3 4 1+2 2+2; do
        fault="inject=write:error=EIO:when=$nth"
        strace -qq -e "$fault" -o "$t/log" "$o" "${plain[@]}" > "$t/reference" 2> "$t/expected"
        expected=$?
        if [[ $nth == 1 || $nth == 2 ]]; then
          status=1
          if [[ $layout == no-newline && $nth == 2 && $((length % 4096)) == 0 ]]; then status=0; fi
          is "GNU $layout write $nth status at $length bytes" "$expected" "$status"
        fi
        strace -qq -e "$fault" -o "$t/log" "$e" "${plain[@]}" > "$t/out" 2> "$t/actual"
        is "$layout write $nth status at $length bytes" "$?" "$expected"
        is "$layout write $nth output at $length bytes" "$(cmp "$t/reference" "$t/out"; echo $?)" 0
        is "$layout write $nth diagnostic at $length bytes" "$(cmp "$t/expected" "$t/actual"; echo $?)" 0
      done
    fi
  done
  if [[ $length -ge 4096 ]]; then
    is "configured long word hands over" "$(BLOOD_ECHO_ORIGINAL="$o" ran "$e" "$word")" 1
    is "configured split hands over" "$(BLOOD_ECHO_ORIGINAL="$o" ran "$e" "$word" "")" 1
    is "configured long -n word hands over" "$(BLOOD_ECHO_ORIGINAL="$o" ran "$e" -n "$word")" 1
    is "long split -n hands over" "$(ran "$e" -n "$word" "")" 1
  fi
done
for length in 4095 4096; do
  printf -v word '%*s' "$length" ''
  is "-ne dispatch at $length bytes" "$(ran "$e" -ne "$word")" "$((length == 4096))"
  is "-e -n dispatch at $length bytes" "$(ran "$e" -e -n "$word")" "$((length == 4096))"
  is "-neE dispatch at $length bytes" "$(ran "$e" -neE "$word")" "$((length == 4096))"
  is "invalid group counts toward $length bytes" "$(ran "$e" "-enZ${word:4}")" "$((length == 4096))"
  is "double dash counts toward $length bytes" "$(ran "$e" -- "${word:3}")" "$((length == 4096))"
  for option in -n -e -ne -en -E -neE -Ene; do
    "$o" "$option" "$word" > /dev/full 2>"$t/expected"
    expected=$?
    "$e" "$option" "$word" > /dev/full 2>"$t/actual"
    is "$option write failure status at $length bytes" "$?" "$expected"
    is "$option write error at $length bytes" "$(cmp "$t/expected" "$t/actual"; echo $?)" 0
  done
done
is "keeps the name it was started under" "$(bash -c 'exec -a some/name "$1" --versio' _ "$e" 2>&1 | head -1)" "$(bash -c 'exec -a some/name "$1" --versio' _ "$o" 2>&1 | head -1)"
is "BLOOD_TOOLS_OFF=1 turns it off" "$(BLOOD_TOOLS_OFF=1 ran "$e" a)" 1
for option in -enZ -neE --; do
  is "disabled $option hands over once" "$(BLOOD_TOOLS_OFF=1 ran "$e" "$option" 'x\c' end)" 1
  "$o" "$option" 'x\c' end > "$t/expected"
  is "disabled $option preserves the full call" "$(cmp "$t/expected" "$t/out"; echo $?)" 0
done
is "disabled plain call respects the override" "$(BLOOD_TOOLS_OFF=1 BLOOD_ECHO_ORIGINAL=/usr/bin/printf "$e" %s ok)" ok
is "BLOOD_TOOLS_OFF=0 doesn't" "$(BLOOD_TOOLS_OFF=0 ran "$e" a)" 0
is "a closed output is the original's" "$(ran bash -c '"$1" a >&-' _ "$e")" 1
is "the variable picks the original" "$(BLOOD_ECHO_ORIGINAL=/usr/bin/printf "$e" -- %s x)" x
ln "$e" "$t/alias"
is "an override naming this binary falls through to the original" "$(BLOOD_ECHO_ORIGINAL="$t/alias" timeout 5 "$e" -n x; echo $?)" x0
is "a relative path in the variable is ignored" "$(BLOOD_ECHO_ORIGINAL=printf "$e" -n x)" x
is "an original that can't run" "$(BLOOD_ECHO_ORIGINAL=/etc/passwd "$e" -n x 2>&1; echo $?)" "echo: cannot run /etc/passwd: Permission denied
126"
is "same status" "$("$e" --help > /dev/full 2>&1; echo $?)" "$("$o" --help > /dev/full 2>&1; echo $?)"
for name in echo some/name $'dir/non-utf8-\xff' ./.libs/lt-example; do
  LC_ALL=C bash -c 'exec -a "$1" "$2" example' _ "$name" "$o" > /dev/full 2>"$t/expected"
  expected=$?
  LC_ALL=C strace -qq -e trace=execve -o "$t/log" bash -c 'exec -a "$1" "$2" example' _ "$name" "$e" > /dev/full 2>"$t/actual"
  is "native write failure status" "$?" "$expected"
  is "native write error includes the invoked name and OS reason" "$(cmp "$t/expected" "$t/actual"; echo $?)" 0
  is "no handover after writing" "$(grep -c '^execve(' "$t/log")" 2
done
is "the build with threads works too" "$("$t/cached" a; "$t/cached" -n b)" "a
b"
# Search only the private working directory, where the sole candidate is the running binary.
sed -i 's/Original.new("echo", "BLOOD_ECHO_ORIGINAL")/Original { name: "bkit-echo", variable: "BLOOD_ECHO_ORIGINAL", folders: ["."] }/' example/main.blood || exit 1
QUICK=1 kit/build.sh "$t/bkit-echo" example becho.main 2>&1 | grep -v "^warning\|emit-ir"
[ -x "$t/bkit-echo" ] || exit 1
is "never starts itself" "$(cd "$t" && timeout 5 ./bkit-echo --help 2>&1; echo $?)" "bkit-echo: the original bkit-echo was not found; set BLOOD_ECHO_ORIGINAL to its absolute path
127"
# The copy's override points at itself, so it would otherwise hand back to ./bkit-echo.
cp "$t/bkit-echo" "$t/copy" || exit 1
is "copies do not hand back to each other" "$(cd "$t" && BLOOD_ECHO_ORIGINAL="$t/copy" timeout 2 strace -qq -e trace=execve -e inject=execve:error=ELOOP:when=4+ -o copy.log ./bkit-echo -n x 2>&1; echo $?)" "bkit-echo: the original bkit-echo was not found; set BLOOD_ECHO_ORIGINAL to its absolute path
127"
is "a copy is never executed" "$(grep -c '^execve(' "$t/copy.log")" 1
is "a missing override still fails" "$(LC_ALL=C BLOOD_ECHO_ORIGINAL="$t/absent" "$e" -n x 2>&1; echo $?)" "echo: cannot run $t/absent: No such file or directory
126"
printf '#!/bin/sh\nprintf ok\nexit 0\n#' > "$t/other" && chmod +x "$t/other" && truncate -r "$e" "$t/other" || exit 1
is "same size alone is not a copy" "$(BLOOD_ECHO_ORIGINAL="$t/other" "$e" -n x; echo $?)" ok0
if command -v qemu-x86_64 > /dev/null; then # what a processor without AVX2 does
  is "an old processor gets the original" "$(qemu-x86_64 -cpu Nehalem -strace "$e" a 2>&1 | grep -c 'execve("/usr/bin/echo"')" 1
fi
# Exercise the baseline gate even on AVX2 hosts. Only the temporary copy sees these search paths.
sed -i '/^int kit_has_avx2(void) {/a\  return 0;' kit/start.c || exit 1
sed -i 's|"/usr/bin/"|"./one/"|; s|"/bin/"|"./two/"|; s|"/usr/sbin/"|"./three/"|; s|"/sbin/"|"./four/"|' kit/start/start.blood || exit 1
QUICK=1 kit/build.sh "$t/gate" example becho.main || exit 1
mkdir "$t/one" "$t/two" "$t/decoy" && ln -s "$o" "$t/decoy/gate" && ln "$t/gate" "$t/one/gate" && ln -s "$o" "$t/two/echo" || exit 1
is "the gate skips itself and ignores PATH" "$(cd "$t" && ulimit -f 1024 && timeout 5 strace -qq -e trace=%file -o gate.log -E PATH=:decoy:: ./gate 2>&1; echo $?)" "this processor lacks AVX2, and the original is missing
127"
is "the gate checks each folder once" "$(grep -Ec '"\./(one|two|three|four)/gate"' "$t/gate.log")" 4
is "a distinct argv[0] still finds the original" "$(cd "$t" && timeout 5 bash -c 'PATH=:: exec -a other/echo ./gate -n ok'; echo $?)" ok0
cp "$t/gate" "$t/two/gate" || exit 1
is "the gate skips copies before trying argv[0]" "$(cd "$t" && timeout 2 strace -qq -e trace=execve -e inject=execve:error=ELOOP:when=5+ -o copy-gate.log bash -c 'exec -a echo ./gate -n ok'; echo $?)" ok0
is "the gate never executes a copy" "$(grep -c 'execve("./two/gate"' "$t/copy-gate.log")" 0
exit $bad
