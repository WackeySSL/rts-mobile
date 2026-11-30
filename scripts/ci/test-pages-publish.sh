#!/usr/bin/env bash
# Offline test of `pages-publish.sh comment`'s live wait (B12): the deadline is LIVE_TIMEOUT s, pushed
# out to LIVE_TIMEOUT s past the start of a Pages build that is still running and started after the
# wait began, never past LIVE_TIMEOUT_MAX s. Stubs `gh`, `curl`, `sleep` and `date` on PATH with a fake
# clock that only `sleep` moves, so a 45 min wait takes a second. No network, no Godot.
# Needs: bash, jq, GNU date. ci.yml runs it in the checks job.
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
# The newest gh-pages run at fake time t: the last line "FROM STATUS CREATED" of FAKE_RUNS whose FROM
# (s after the start) is <= t; CREATED is s after the start, may be negative. No line: none running.
cat >"$root/bin/gh" <<SH
#!/usr/bin/env bash
echo "gh \$*" >>"\$FAKE_ROOT/gh.log"
args="\$*"
t=\$((\$(cat "\$FAKE_ROOT/now") - $T0))
case "\$args" in
  *"actions/runs"*)
    status=completed created=0
    while read -r from st cr; do
      [ -n "\$from" ] && [ "\$from" -le "\$t" ] && { status="\$st"; created="\$cr"; }
    done <<<"\${FAKE_RUNS:-}"
    iso="\$("$real_date" -u -d "@\$(($T0 + created))" +%Y-%m-%dT%H:%M:%SZ)"
    case "\$args" in
      *conclusion*) printf '%s\tsuccess\t%s\n' "\$status" deadbeef ;;
      *) printf '%s\t%s\n' "\$status" "\$iso" ;;
    esac
    ;;
  *"git/ref/heads/gh-pages"*) echo cafef00d ;;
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

FAKE_LIVE_AT=300 FAKE_RUNS="" \
  run "live within the first deadline" 0 "**Web preview** for"
FAKE_LIVE_AT="" FAKE_RUNS="" \
  run "no build running: times out at LIVE_TIMEOUT" 1 "not live after 900 s"
FAKE_LIVE_AT=1200 FAKE_RUNS="600 in_progress 600" \
  run "a build that started in the wait moves the deadline, then goes live" 0 \
  "started 600 s into the wait is running; waiting until 1500 s" "**Web preview** for"
FAKE_LIVE_AT="" FAKE_RUNS="0 in_progress 0
300 in_progress 300
600 in_progress 600
900 queued 900
1200 in_progress 1200
1500 in_progress 1500
1800 in_progress 1800
2100 in_progress 2100
2400 in_progress 2400" \
  run "a burst that never ends stops at LIVE_TIMEOUT_MAX" 1 "waiting until 2700 s" "not live after 2700 s"
FAKE_LIVE_AT="" FAKE_RUNS="0 in_progress -60" \
  run "a build that started before the wait does not move the deadline" 1 "not live after 900 s"
FAKE_LIVE_AT="" FAKE_RUNS="600 completed 600" \
  run "a finished build does not move the deadline" 1 "not live after 900 s"

# Usage: LIVE_TIMEOUT_MAX must be a non-negative integer.
# Every other input is valid (and the wait is 0 s), so only that check can give exit 2.
got=0
echo "$T0" >"$root/now"
PATH="$root/bin:$PATH" FAKE_ROOT="$root" PR=7 HEAD_SHA="$(printf 'a%.0s' {1..40})" \
  GITHUB_REPOSITORY=owner/repo GH_TOKEN=x RUNNER_TEMP="$root" PAGES_URL=http://pages/pr-7/ \
  LIVE_TIMEOUT=0 LIVE_TIMEOUT_MAX=soon bash "$repo/scripts/ci/pages-publish.sh" comment \
  >/dev/null 2>&1 || got=$?
if [ "$got" -eq 2 ]; then echo "ok   a bad LIVE_TIMEOUT_MAX is exit 2"; else
  echo "FAIL a bad LIVE_TIMEOUT_MAX: exit $got, want 2"
  failed=1
fi

# skip (CI1): a docs-only PR gets the sticky comment and nothing else: no gh-pages clone, no push, no
# Pages build request.
got=0
: >"$root/comments"
: >"$root/gh.log"
PATH="$root/bin:$PATH" FAKE_ROOT="$root" PR=7 HEAD_SHA="$(printf 'b%.0s' {1..40})" \
  GITHUB_REPOSITORY=owner/repo GH_TOKEN=x RUNNER_TEMP="$root" PAGES_URL=http://pages/pr-7/ \
  bash "$repo/scripts/ci/pages-publish.sh" skip >/dev/null 2>&1 || got=$?
if [ "$got" -eq 0 ] && grep -qF "documentation only" "$root/comments" && grep -qF "bbbbbbb" "$root/comments" &&
  ! grep -qE "pages/builds|git/" "$root/gh.log" && [ ! -e "$root/gh-pages-site" ]; then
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
