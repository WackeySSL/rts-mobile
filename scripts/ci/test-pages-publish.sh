#!/usr/bin/env bash
# Offline test of pages-publish.sh against B19's deploy flow (Pages source "GitHub Actions"):
#  - `comment` only polls build.txt for LIVE_TIMEOUT s (2700 by default): no Pages build requests, no
#    reads of Actions runs, no deadline extension (B12's, removed with the builds that cancelled
#    each other);
#  - `publish` pushes pr-<n>/ to a local bare gh-pages and dispatches pages-deploy.yml on main, also
#    when the folder was already up to date; `remove` dispatches only when it pushed;
#  - `skip` comments and touches nothing else.
# Stubs `gh`, `curl`, `sleep` and `date` on PATH with a fake clock that only `sleep` moves, so a
# 45 min wait takes a second. No network, no Godot.
# Needs: bash, git, jq, GNU date. ci.yml runs it in the checks job.
# Usage: bash scripts/ci/test-pages-publish.sh      Exit: 0 all cases pass, 1 a case failed, 3 a tool is missing.
set -euo pipefail
command -v jq >/dev/null 2>&1 || {
  echo "test-pages-publish: jq is missing" >&2
  exit 3
}
repo="$(cd "$(dirname "$0")/../.." && pwd -P)"
root="$(mktemp -d)"
trap 'rm -rf "${root:?}"' EXIT
mkdir -p "$root/bin"
real_date="$(command -v date)"
T0=1800000000 # the fake clock's start, epoch seconds

# The clock: `sleep N` adds N; `date +%s` reads it; `date -d ...` is the real date (ISO parsing).
cat >"$root/bin/sleep" <<'SH'
#!/usr/bin/env bash
echo $(($(cat "$FAKE_ROOT/now") + ${1%.*})) >"$FAKE_ROOT/now"
SH
cat >"$root/bin/date" <<SH
#!/usr/bin/env bash
for a in "\$@"; do [ "\$a" = -d ] && exec "$real_date" "\$@"; done
if [ "\${1:-}" = +%s ]; then cat "\$FAKE_ROOT/now"; else exec "$real_date" "\$@"; fi
SH
# build.txt serves HEAD_SHA from FAKE_LIVE_AT s after the start on (never when it is empty).
cat >"$root/bin/curl" <<SH
#!/usr/bin/env bash
t=\$((\$(cat "\$FAKE_ROOT/now") - $T0))
if [ -n "\${FAKE_LIVE_AT:-}" ] && [ "\$t" -ge "\$FAKE_LIVE_AT" ]; then echo "\$HEAD_SHA"; else echo old; fi
SH
# gh logs every call; comments are collected in FAKE_ROOT/comments.
cat >"$root/bin/gh" <<SH
#!/usr/bin/env bash
echo "gh \$*" >>"\$FAKE_ROOT/gh.log"
args="\$*"
case "\$args" in
  *"comments?per_page"*) echo '[]' ;;
  *"-X POST"*"/comments"* | *"-X PATCH"*)
    for a in "\$@"; do case "\$a" in body=*) printf '%s\n' "\${a#body=}" >>"\$FAKE_ROOT/comments" ;; esac; done
    echo '{}'
    ;;
  *) echo '{}' ;;
esac
SH
chmod +x "$root/bin/"*

failed=0
# run NAME WANT_EXIT GREP... : runs `comment` with the FAKE_* env set by the caller; checks the exit
# code and that each GREP pattern is in the output or the comments.
run() {
  local name="$1" want="$2" got=0 out
  shift 2
  echo "$T0" >"$root/now"
  : >"$root/comments"
  : >"$root/gh.log"
  out="$(
    PATH="$root/bin:$PATH" FAKE_ROOT="$root" PR=7 HEAD_SHA="$(printf 'a%.0s' {1..40})" \
      GITHUB_REPOSITORY=owner/repo GH_TOKEN=x RUNNER_TEMP="$root" PAGES_URL=http://pages/pr-7/ \
      bash "$repo/scripts/ci/pages-publish.sh" comment 2>&1
  )" || got=$?
  if [ "$got" -ne "$want" ]; then
    echo "FAIL $name: exit $got, want $want"
    printf '%s\n' "$out" | tail -5
    failed=1
    return
  fi
  for pattern in "$@"; do
    if ! grep -qF -- "$pattern" <<<"$out$(cat "$root/comments")"; then
      echo "FAIL $name: no \"$pattern\""
      printf '%s\n' "$out" | tail -5
      failed=1
      return
    fi
  done
  echo "ok   $name"
}

FAKE_LIVE_AT=300 run "live within the wait" 0 "**Web preview** for"
FAKE_LIVE_AT=2600 run "live late in a long burst, still inside the wait" 0 "**Web preview** for"
FAKE_LIVE_AT="" run "never live: times out at LIVE_TIMEOUT (2700 s)" 1 "not live after 2700 s" "not live (timed out)"
FAKE_LIVE_AT=2800 run "live only after LIVE_TIMEOUT: times out" 1 "not live after 2700 s"
# The wait asks GitHub for nothing but the sticky comment.
if grep -qE "pages/builds|actions/runs|dispatches" "$root/gh.log"; then
  echo "FAIL comment called a Pages or Actions API: $(grep -E "pages/builds|actions/runs|dispatches" "$root/gh.log" | head -3)"
  failed=1
else
  echo "ok   comment reads only build.txt and the sticky comment"
fi

# Usage: LIVE_TIMEOUT must be a non-negative integer; B12's knobs are gone.
got=0
echo "$T0" >"$root/now"
PATH="$root/bin:$PATH" FAKE_ROOT="$root" PR=7 HEAD_SHA="$(printf 'a%.0s' {1..40})" \
  GITHUB_REPOSITORY=owner/repo GH_TOKEN=x RUNNER_TEMP="$root" PAGES_URL=http://pages/pr-7/ \
  LIVE_TIMEOUT=soon bash "$repo/scripts/ci/pages-publish.sh" comment \
  >/dev/null 2>&1 || got=$?
if [ "$got" -eq 2 ]; then echo "ok   a bad LIVE_TIMEOUT is exit 2"; else
  echo "FAIL a bad LIVE_TIMEOUT: exit $got, want 2"
  failed=1
fi
if grep -qE "LIVE_TIMEOUT_MAX|BUILD_REQUEST_AFTER|pages/builds" "$repo/scripts/ci/pages-publish.sh"; then
  echo "FAIL pages-publish.sh still names a Pages build request or B12's deadline knobs"
  failed=1
fi

# publish and remove against a local bare repository standing in for origin.
git init -q --bare "$root/origin.git"
mkdir -p "$root/web"
for f in index.html index.js index.wasm index.pck; do echo "$f" >"$root/web/$f"; done
sha="$(printf 'c%.0s' {1..40})"
echo "$sha" >"$root/web/build.txt"
# site NAME CMD WANT_DISPATCHES: runs CMD, checks exit 0 and the number of deploy dispatches on main.
site() {
  local name="$1" cmd="$2" want="$3" got=0 out n
  : >"$root/gh.log"
  out="$(
    PATH="$root/bin:$PATH" FAKE_ROOT="$root" PR=7 HEAD_SHA="$sha" GITHUB_REPOSITORY=owner/repo GH_TOKEN="" \
      RUNNER_TEMP="$root" BUILD_DIR="$root/web" REMOTE_URL="$root/origin.git" PUSH_RETRY_SLEEP=0 \
      bash "$repo/scripts/ci/pages-publish.sh" "$cmd" 2>&1
  )" || got=$?
  n="$(grep -c -- "-X POST repos/owner/repo/actions/workflows/pages-deploy.yml/dispatches -f ref=main" "$root/gh.log" || true)"
  if [ "$got" -ne 0 ] || [ "$n" -ne "$want" ]; then
    echo "FAIL $name: exit $got, $n dispatches (want $want)"
    printf '%s\n' "$out" | tail -5
    failed=1
  else
    echo "ok   $name"
  fi
}
site "publish pushes and dispatches a deploy" publish 1
if [ "$(git -C "$root/origin.git" show gh-pages:pr-7/build.txt 2>/dev/null)" != "$sha" ]; then
  echo "FAIL publish: gh-pages:pr-7/build.txt is not HEAD_SHA"
  failed=1
fi
site "publish of an unchanged folder still dispatches" publish 1
site "remove pushes and dispatches" remove 1
site "remove of an absent folder pushes nothing and does not dispatch" remove 0

# skip (CI1): a docs-only PR gets the sticky comment and nothing else: no gh-pages clone, no push, no
# deploy dispatch.
got=0
: >"$root/comments"
: >"$root/gh.log"
PATH="$root/bin:$PATH" FAKE_ROOT="$root" PR=7 HEAD_SHA="$(printf 'b%.0s' {1..40})" \
  GITHUB_REPOSITORY=owner/repo GH_TOKEN=x RUNNER_TEMP="$root" PAGES_URL=http://pages/pr-7/ \
  bash "$repo/scripts/ci/pages-publish.sh" skip >/dev/null 2>&1 || got=$?
if [ "$got" -eq 0 ] && grep -qF "documentation only" "$root/comments" && grep -qF "bbbbbbb" "$root/comments" &&
  ! grep -qE "pages/builds|dispatches|git/" "$root/gh.log" && [ ! -e "$root/gh-pages-site" ]; then
  echo "ok   skip comments and touches nothing else"
else
  echo "FAIL skip: exit $got, comments: $(cat "$root/comments"), gh: $(cat "$root/gh.log")"
  failed=1
fi

if [ "$failed" -ne 0 ]; then
  echo "test-pages-publish: FAILED"
  exit 1
fi
echo "test-pages-publish: OK"
