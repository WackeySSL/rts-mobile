#!/usr/bin/env bash
# Offline test of scripts/ci/check-music-licence.sh (plan row R1): cleared manifests pass, a
# creator-dev file blocks and is named, a missing, broken or empty manifest and an unknown or
# missing licence are exit 2, bad arguments are exit 2, and the real manifest is readable (0 or 1).
set -euo pipefail
cd "$(dirname "${BASH_SOURCE[0]}")/../.."

CHECK="bash scripts/ci/check-music-licence.sh"
tmp="$(mktemp -d)"
trap 'rm -rf "$tmp"' EXIT
fail() { echo "test-check-music-licence: FAIL $*" >&2; exit 1; }

# expect <label> <exit code> <args...>: runs the check, keeps its stderr in $tmp/err.
expect() {
  local label="$1" want="$2" got=0
  shift 2
  $CHECK "$@" >"$tmp/out" 2>"$tmp/err" || got=$?
  [ "$got" -eq "$want" ] || fail "$label: exit $got, want $want ($(cat "$tmp/err"))"
}
manifest() { printf '{"note": "fixture", "files": [%s]}\n' "$2" >"$tmp/$1"; }
entry() { printf '{"file": "assets/audio/music/%s.ogg", "music_licence": "%s"}' "$1" "$2"; }

manifest cleared.json "$(entry a company-use), $(entry b written-confirmation)"
expect "all cleared" 0 --manifest "$tmp/cleared.json"
grep -q "all 2 music files are cleared" "$tmp/out" || fail "all cleared: no summary line"

manifest blocked.json "$(entry a company-use), $(entry b creator-dev), $(entry c creator-dev)"
expect "creator-dev blocks" 1 --manifest "$tmp/blocked.json"
grep -q "BLOCKED assets/audio/music/b.ogg" "$tmp/err" || fail "creator-dev: b.ogg not named"
grep -q "BLOCKED assets/audio/music/c.ogg" "$tmp/err" || fail "creator-dev: c.ogg not named"
grep -q "2 of 3 music files" "$tmp/err" || fail "creator-dev: no count"

manifest unknown.json "$(entry a company-use), $(entry b free-for-all)"
expect "unknown licence" 2 --manifest "$tmp/unknown.json"
manifest missing_field.json '{"file": "assets/audio/music/a.ogg"}'
expect "missing licence" 2 --manifest "$tmp/missing_field.json"
manifest empty.json ""
expect "no files" 2 --manifest "$tmp/empty.json"
printf '{"files": [' >"$tmp/broken.json"
expect "broken json" 2 --manifest "$tmp/broken.json"
printf '{"note": "no files key"}\n' >"$tmp/nofiles.json"
expect "no files key" 2 --manifest "$tmp/nofiles.json"
expect "no manifest" 2 --manifest "$tmp/absent.json"
expect "--manifest without a path" 2 --manifest
expect "unknown argument" 2 --release

# The real manifest is readable: 0 once every file is cleared, 1 while one is creator-dev.
got=0
$CHECK >/dev/null 2>"$tmp/err" || got=$?
[ "$got" -eq 0 ] || [ "$got" -eq 1 ] || fail "the real manifest: exit $got ($(cat "$tmp/err"))"

echo "test-check-music-licence: all cases pass"
