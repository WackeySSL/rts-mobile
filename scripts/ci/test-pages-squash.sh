#!/usr/bin/env bash
# Offline test of scripts/ci/pages-squash.sh against a local bare repository standing in for GitHub, with a
# stub `gh`. Cases: the dry run pushes nothing; a real run leaves ONE commit with the same tree; only gh-pages
# moves (main and a tag are untouched); a push that lands between the script's fetch and its push is NOT
# overwritten (the lease fails, exit 1); prune_closed removes only closed pr-<n>/ folders and keeps open ones,
# an unreadable one and the root files. No network. ci.yml runs it in the checks job.
# Usage: bash scripts/ci/test-pages-squash.sh      Exit: 0 all cases pass, 1 a case failed.
set -euo pipefail
repo="$(cd "$(dirname "$0")/../.." && pwd -P)"
script="$repo/scripts/ci/pages-squash.sh"
root="$(mktemp -d)"
trap 'rm -rf "${root:?}"' EXIT
fails=0
fail() { echo "FAIL: $*"; fails=$((fails + 1)); }

export GIT_AUTHOR_NAME=t GIT_AUTHOR_EMAIL=t@t GIT_COMMITTER_NAME=t GIT_COMMITTER_EMAIL=t@t
export GITHUB_REPOSITORY=acme/rts GH_TOKEN=
unset GH_TOKEN

# PR states of the stub gh: pr-1 open, pr-2 closed, pr-3 unreadable (gh fails).
mkdir -p "$root/bin"
cat >"$root/bin/gh" <<'SH'
#!/usr/bin/env bash
case "$*" in
  *pulls/1*) echo open ;;
  *pulls/2*) echo closed ;;
  *pages-deploy.yml/dispatches*) exit 0 ;;
  *) exit 1 ;;
esac
SH
chmod +x "$root/bin/gh"
export PATH="$root/bin:$PATH"

# new_remote: a bare repo with main, a tag, and a gh-pages of three commits holding index, .nojekyll and pr-1..3.
new_remote() {
  rm -rf "$root/remote.git" "$root/seed"
  git init -q --bare -b main "$root/remote.git"
  git init -q -b main "$root/seed"
  git -C "$root/seed" remote add origin "$root/remote.git"
  echo code >"$root/seed/code.txt"
  git -C "$root/seed" add -A && git -C "$root/seed" commit -q -m code
  git -C "$root/seed" tag v1
  git -C "$root/seed" checkout -q --orphan gh-pages
  git -C "$root/seed" rm -rq --cached . && rm -f "$root/seed/code.txt"
  touch "$root/seed/.nojekyll"
  for n in 1 2 3; do
    mkdir -p "$root/seed/pr-$n"
    echo "build $n" >"$root/seed/pr-$n/build.txt"
    echo main >"$root/seed/index.html"
    git -C "$root/seed" add -A && git -C "$root/seed" commit -q -m "preview $n"
  done
  git -C "$root/seed" push -q origin main gh-pages v1
}
remote_rev() { git -C "$root/remote.git" rev-parse "$1"; }
count() { git -C "$root/remote.git" rev-list --count "$1"; }
tree() { git -C "$root/remote.git" ls-tree -r --name-only gh-pages | tr '\n' ' '; }
run() { REMOTE_URL="$root/remote.git" WORK_DIR="$root/work" bash "$script" "$@" >"$root/out.txt" 2>&1; }

# 1. Dry run: nothing moves.
new_remote
before="$(remote_rev gh-pages)"
DRY_RUN=true run || fail "dry run exited non-zero: $(cat "$root/out.txt")"
[ "$(remote_rev gh-pages)" = "$before" ] || fail "dry run moved gh-pages"
[ ! -e "$root/work/gh-pages-squash" ] || fail "the scratch clone was not removed"

# 2. Real run: one commit, same tree, other refs untouched.
new_remote
main_before="$(remote_rev main)"
tag_before="$(remote_rev v1)"
tree_before="$(tree)"
DRY_RUN=false run || fail "real run exited non-zero: $(cat "$root/out.txt")"
[ "$(count gh-pages)" = 1 ] || fail "gh-pages has $(count gh-pages) commits, wanted 1"
[ "$(tree)" = "$tree_before" ] || fail "tree changed: '$(tree)' vs '$tree_before'"
[ "$(remote_rev main)" = "$main_before" ] || fail "main moved"
[ "$(remote_rev v1)" = "$tag_before" ] || fail "the tag moved"

# 3. A push lands after the script's fetch: the lease rejects the squash and the new commit survives.
new_remote
# Wrap git so that the first `push` is preceded by a competing deploy push to gh-pages.
real_git="$(command -v git)"
cat >"$root/bin/git" <<SH
#!/usr/bin/env bash
if [ ! -e "$root/raced" ]; then
  for a in "\$@"; do
    if [ "\$a" = push ]; then
      touch "$root/raced"
      work="\$(mktemp -d)"
      "$real_git" clone -q -b gh-pages "$root/remote.git" "\$work/c"
      echo late >"\$work/c/late.txt"
      "$real_git" -C "\$work/c" add -A
      "$real_git" -C "\$work/c" commit -q -m "late deploy"
      "$real_git" -C "\$work/c" push -q origin gh-pages
      break
    fi
  done
fi
exec "$real_git" "\$@"
SH
chmod +x "$root/bin/git"
rm -f "$root/raced"
if DRY_RUN=false run; then fail "a lost lease must exit non-zero"; fi
grep -q "moved since" "$root/out.txt" || fail "the lease failure was not reported: $(cat "$root/out.txt")"
[ "$(count gh-pages)" = 4 ] || fail "the late deploy was overwritten (commits: $(count gh-pages))"
git -C "$root/remote.git" cat-file -e gh-pages:late.txt || fail "late.txt is gone"
rm -f "$root/bin/git"

# 4. prune_closed: pr-2 (closed) goes; pr-1 (open), pr-3 (unreadable), index and .nojekyll stay.
new_remote
DRY_RUN=false PRUNE_CLOSED=true run || fail "prune run exited non-zero: $(cat "$root/out.txt")"
t="$(tree)"
case "$t" in *pr-2/*) fail "pr-2 was not pruned: $t" ;; esac
for keep in pr-1/build.txt pr-3/build.txt index.html .nojekyll; do
  case "$t" in *"$keep"*) ;; *) fail "$keep was removed: $t" ;; esac
done
[ "$(count gh-pages)" = 1 ] || fail "prune run left $(count gh-pages) commits"

# 5. Bad flag value.
if DRY_RUN=maybe run; then fail "DRY_RUN=maybe must exit 2"; fi

if [ "$fails" -ne 0 ]; then
  echo "test-pages-squash: $fails case(s) failed"
  exit 1
fi
echo "test-pages-squash: ok"
