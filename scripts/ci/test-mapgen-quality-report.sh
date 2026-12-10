#!/usr/bin/env bash
# Offline tests of scripts/ci/mapgen-quality-report.py (plan row P696 part b) on hand-made reports:
# a clean report and one with kit fallbacks both pass (exit 0: a fallback count is no gate); an
# invalid map (ok false, or MapCheck problems) and an asymmetric map are each a problem (exit 1); a
# missing or malformed report is exit 2.
# Usage: bash scripts/ci/test-mapgen-quality-report.sh   (ci.yml's checks job)
set -euo pipefail
cd "$(dirname "${BASH_SOURCE[0]}")/../.."
work="$(mktemp -d)"
trap 'rm -rf "$work"' EXIT
fails=0
check() { # name, expected exit, report file, text the output must hold
  local code=0
  python3 -I scripts/ci/mapgen-quality-report.py "$work/$3" --out "$work/out.md" >"$work/stdout" 2>&1 || code=$?
  if [ "$code" -ne "$2" ] || ! grep -qF -- "$4" "$work/stdout"; then
    echo "FAIL: $1 (exit $code, wanted $2 and '$4')"
    cat "$work/stdout"
    fails=$((fails + 1))
  else
    echo "ok: $1"
  fi
}
map() { # seed, ok, fallback, problems JSON, symmetric, ground, ramps, props
  printf '{"type":"map_2","size":48,"seed":%d,"ok":%s,"fallback":%s,"outline_misses":1,"visits":1000,"budget":3000000,"rerolls":2,"problems":%s,"symmetric":%s,"kit":{"ground":%d,"ramps":%d,"props":%d}}' "$@"
}
report() { printf '{"version":11,"commit":"abc","maps":[%s]}' "$2" >"$work/$1"; }

report clean.json "$(map 1 true false '[]' true 0 0 0),$(map 2 true false '[]' true 0 0 0)"
check "clean" 0 clean.json "| 48 | 2 | 0 | 0 | 0 | 0 (0) | 0 | 0 | 0 | 2 | 1000 / 3000000 | 2 |"
report kit.json "$(map 1 true false '[]' true 3 1 2),$(map 2 true true '[]' true 0 0 0)"
check "fallbacks are counted, not gated" 0 kit.json "| 48 | 2 | 1 | 0 | 0 | 6 (1) | 3 | 1 | 2 | 2 | 1000 / 3000000 | 2 |"
report notok.json "$(map 1 false false '["refused"]' false 0 0 0)"
check "a map that is not ok" 1 notok.json "map_2 48 seed 1: invalid: refused"
report bad.json "$(map 1 true false '["an ore field is cut off"]' true 0 0 0)"
check "a MapCheck problem" 1 bad.json "map_2 48 seed 1: invalid: an ore field is cut off"
report asym.json "$(map 1 true false '[]' false 0 0 0)"
check "an asymmetric map" 1 asym.json "map_2 48 seed 1: not symmetric"
check "missing report" 2 nothing.json "cannot read"
printf 'not json' >"$work/broken.json"
check "malformed report" 2 broken.json "cannot read"
printf '{"version":11}' >"$work/keyless.json"
check "a report without maps" 2 keyless.json "cannot read"
if [ "$fails" -ne 0 ]; then
  echo "$fails test(s) failed"
  exit 1
fi
echo "all mapgen-quality report tests passed"
