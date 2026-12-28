#!/bin/bash
# Put the kit into a tool's repository, or check that its copy is still the released one.
#   ./copy.sh REPOSITORY            replaces REPOSITORY/kit
#   ./copy.sh --check REPOSITORY    compares it with the tag its VERSION names; prints what differs
set -euo pipefail
unset CDPATH
# Keep the final slash through command substitution so it cannot strip path newlines.
case $0 in */*) here=${0%/*}/ ;; *) here=./ ;; esac
here=$(cd -P -- "$here" && printf '%s/' "$PWD")
here=${here%/}
check=; [ "${1:-}" != --check ] || { check=1; shift; }
[ $# -eq 1 ] && [ -d "$1" ] || { sed -n 3,4p "$0" >&2; exit 2; }
repo=$(cd -P -- "$1/" && printf '%s/' "$PWD")
repo=${repo%/}
to=$repo/kit
# A calling hook's repository variables override git -C, even for tag lookups.
repo_vars=$(git rev-parse --local-env-vars)
unset $repo_vars
# Compare and extract the objects named by the release, ignoring local replacement refs.
export GIT_NO_REPLACE_OBJECTS=1
# Staging directories must remain accessible to their owner, including during cleanup.
umask u=rwx
is_kit() {
  # Released manifests start with Package { name: "bkit". Never search inside dependencies.
  [ -d "$1" ] && [ ! -L "$1" ] && [ -f "$1/VERSION" ] && [ ! -L "$1/VERSION" ] &&
    [ -f "$1/package.blood" ] && [ ! -L "$1/package.blood" ] &&
    awk '
      { sub(/\/\/.*/, ""); manifest = manifest " " $0 }
      END { exit !(manifest ~ /^[[:space:]]*Package[[:space:]]*[{][[:space:]]*name[[:space:]]*:[[:space:]]*"bkit"([[:space:],}]|$)/) }
    ' "$1/package.blood"
}
installed=
# Both sources are named kit. Target the parent so an arriving directory can't
# become a container for the move. BSD and GNU mv -n can skip with status zero.
move_kit() {
  mv -n "$1" "$repo/" && [ ! -e "$1" ] && [ ! -L "$1" ]
}
cleanup() {
  if [ -z "$installed" ] && { [ -e "$w/previous/kit" ] || [ -L "$w/previous/kit" ]; }; then
    if ! move_kit "$w/previous/kit"; then
      echo "previous kit saved at $w/previous/kit" >&2
      return
    fi
  fi
  rm -rf "$w"
}

if [ -n "$check" ]; then
  # Read the version only from a real directory and a regular file.
  if [ -L "$to" ] || [ ! -d "$to" ] || [ -L "$to/VERSION" ] || [ ! -f "$to/VERSION" ]; then
    echo "$to must be a directory with a regular VERSION file" >&2
    exit 1
  fi
  v=v$(cat "$to/VERSION")
  w=$(mktemp -d)
  mask=0022
else
  if [ "$to" -ef "$here/kit" ]; then echo "refusing to replace the source kit" >&2; exit 1; fi
  replace=
  if [ -e "$to" ] || [ -L "$to" ]; then
    # Keep a reference to the directory we validate, even if another writer replaces it.
    [ ! -L "$to" ] && cd -P "$to" && is_kit . || { echo "$to is not a copy of the kit" >&2; exit 1; }
    replace=1
  fi
  v=v$(cat "$here/kit/VERSION")
  # Stage on the destination filesystem. Keep the old tree until the second rename succeeds.
  w=$(mktemp -d "$repo/.bkit.XXXXXXXX")
fi
trap cleanup EXIT
tag=$(git -C "$here" rev-parse --verify "refs/tags/$v^{commit}")
if [ -z "$check" ]; then
  # Rebuild just the tracked kit entries without the checkout's assume-unchanged
  # flags or cached stat data. Never refresh or change the source index.
  git -C "$here" ls-files --stage -z -- kit |
    GIT_INDEX_FILE="$w/index" git -C "$here" -c core.splitIndex=false -c core.ignoreStat=false update-index -z --index-info
  # Check staged changes independently, even if the files on disk match the tag.
  GIT_INDEX_FILE="$w/index" git -C "$here" diff --cached --quiet "$tag" -- kit ||
    { echo "the staged kit differs from $v" >&2; exit 1; }
  GIT_INDEX_FILE="$w/index" git -C "$here" -c core.filemode=true -c core.symlinks=true diff --quiet "$tag" -- kit ||
    { echo "the kit has changed since $v; raise kit/VERSION and tag it first" >&2; exit 1; }

  # Preserve group and other restrictions from both masks, but keep the owner's
  # executable bit from the tag. Git defaults to 0002 and also accepts "user".
  mask=$(umask)
  if [ "$(git -C "$here" config --default 0002 --get tar.umask)" != user ]; then
    archive_mask=$(git -C "$here" config --int --default 2 --get tar.umask)
    mask=$((mask | (archive_mask & 0077)))
  fi
fi

# Archive the tree so export-subst cannot expand commit placeholders. Check the
# extracted files against the tag before trusting an archive subject to export-ignore.
git -C "$here" -c tar.umask="$mask" archive "$tag^{tree}" kit | tar xp -C "$w"
# Compare raw blobs: a Git diff could normalize away changes such as CRLF conversion.
git -C "$here" ls-tree -rz "$tag" -- kit |
while IFS= read -r -d '' entry; do
  path=${entry#*$'\t'}
  meta=${entry%%$'\t'*}
  file=$w/$path
  case ${meta%% *} in
    100644|100755)
      [ -f "$file" ] && [ ! -L "$file" ] || exit 1
      mode=100644
      executable=$(find "$file" -perm -100 -print) || exit 1
      if [ -n "$executable" ]; then mode=100755; fi
      [ "$mode" = "${meta%% *}" ] || exit 1
      git -C "$here" cat-file blob "${meta##* }" | cmp -s - "$file" || exit 1
      # The source diff can hide edits through Git's clean filters.
      if [ -z "$check" ] && ! cmp -s "$file" "$here/$path"; then
        echo "$path differs from the raw bytes in $v" >&2
        exit 1
      fi ;;
    120000)
      [ -L "$file" ] || exit 1
      { git -C "$here" cat-file blob "${meta##* }" && echo; } | cmp -s - <(readlink "$file") || exit 1 ;;
    *) exit 1 ;;
  esac
done || { echo "kit verification failed for $v; check source files and Git attributes" >&2; exit 1; }

if [ -n "$check" ]; then
  # Recursive diff catches extra directories and special files. Git also checks the executable bit.
  diff -r --no-dereference "$w/kit" "$to"
  git diff --no-index --no-ext-diff --no-textconv --summary -- "$w/kit" "$to"
  echo "kit $v, unchanged"
  exit
fi

is_kit "$w/kit" && [ "v$(cat "$w/kit/VERSION")" = "$v" ] || { echo "invalid kit in $v" >&2; exit 1; }
if [ -n "$replace" ]; then
  # Git worktrees can use a file. Mercurial, Subversion and Jujutsu use directories.
  find -P . \( -name .git -o \
    \( -name .hg -o -name .svn -o -name .jj \) -type d \) -prune -print0 \
    -o -name HEAD \( -type f -o -type l \) -print0 > "$w/markers" || exit 1
  while IFS= read -r -d '' marker; do
    if [[ $marker = */HEAD ]]; then
      # Validate the exact directory, without discovering a parent repository
      # or letting Git follow linked storage outside the tree.
      dir=${marker%/*}
      if [ -L "$dir/objects" ] && [ -L "$dir/refs" ] &&
         { [ -L "$dir/packed-refs" ] || [ ! -f "$dir/packed-refs" ]; }; then
        # Reflogs can retain old tips even when all current branches are external.
        logs=
        if [ ! -L "$dir/logs" ] && [ -d "$dir/logs" ]; then
          logs=$(cd -P "$dir" && find -P logs -type f -size +0c \
            \( -path logs/HEAD -o -path 'logs/refs/heads/*' \) -print) || exit 1
        fi
        if [ -z "$logs" ]; then
          [ ! -L "$marker" ] || continue
          tip=$(head -c 65 "$marker")
          [[ $tip =~ ^([[:xdigit:]]{40}|[[:xdigit:]]{64})[[:space:]]*$ ]] || continue
        fi
      fi
      [ -L "$dir/objects" ] || [ -d "$dir/objects" ] || continue
      [ -L "$dir/refs" ] || [ -d "$dir/refs" ] || continue
      if [ -L "$marker" ]; then
        # Git accepts legacy HEAD links starting with refs/. Never open the target.
        target=$(readlink "$marker") || exit 1
        [[ $target = refs/* ]] || continue
      elif [ -r "$marker" ] && [ ! -L "$dir/commondir" ] && [ ! -e "$dir/commondir" ]; then
        if [ -L "$dir/objects" ] || [ -L "$dir/refs" ]; then
          # Let Git validate HEAD against private directories, never linked storage.
          dir=$w/probe
          mkdir -p "$dir/objects" "$dir/refs"
          head -c 256 "$marker" > "$dir/HEAD"
        fi
        git rev-parse --resolve-git-dir "$dir" >/dev/null 2>&1 || continue
      fi
    fi
    echo "refusing to replace $to containing version control metadata" >&2
    exit 1
  done < "$w/markers"
  mkdir "$w/previous"
  mv "$to" "$w/previous/"
  if [ -L "$w/previous/kit" ] || [ ! "$w/previous/kit" -ef . ]; then
    echo "$to changed during copy" >&2
    exit 1
  fi
  cd "$repo"
fi
move_kit "$w/kit" || { echo "could not install kit at $to" >&2; exit 1; }
installed=1
echo "kit $v copied to $to"
