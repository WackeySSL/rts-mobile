#!/usr/bin/env bash
# Offline tests of scripts/ci/ai-generated-report.py (plan row P697) on hand-made reports: an
# all-passed report passes with its table; a match with a problem, and a refused map at size 56,
# are each a problem (exit 1); a refused map at size 48 is counted and passes; a missing or
# malformed report is exit 2.
# Usage: bash scripts/ci/test-ai-generated-report.sh   (ci.yml's checks job)
set -euo pipefail
cd "$(dirname "${BASH_SOURCE[0]}")/../.."
work="$(mktemp -d)"
trap 'rm -rf "$work"' EXIT
fails=0
run() { python3 -I scripts/ci/ai-generated-report.py "$@"; }
check() { # name, expected exit, report file, text the output must hold
  local code=0
  run "$work/$3" --out "$work/out.md" >"$work/stdout" 2>&1 || code=$?
  if [ "$code" -ne "$2" ] || ! grep -qF -- "$4" "$work/stdout"; then
    echo "FAIL: $1 (exit $code, wanted $2 and '$4')"
    cat "$work/stdout"
    fails=$((fails + 1))
  else
    echo "ok: $1"
  fi
}
report() { # file, matches JSON
  printf '{"schema":1,"commit":"abc1234","impl":"native","ticks":6000,"tick_rate":15,"matches":[%s]}' "$2" >"$work/$1"
}
player() { printf '{"player":%d,"stall_attacks":%d,"stall_scouts":%d}' "$@"; }
played() { # type, size, seed, end, problems JSON
  printf '{"type":"%s","size":%d,"seed":%d,"refused":false,"end":"%s","problems":%s,"players":[%s,%s]}' \
    "$1" "$2" "$3" "$4" "$5" "$(player 1 1 0)" "$(player 2 0 2)"
}
refused() { printf '{"type":"%s","size":%d,"seed":%d,"refused":true,"problems":[]}' "$@"; }

report good.json "$(played map_3 56 1 timeout '[]'),$(played map_3 56 2 victory '[]')"
check "all passed" 0 good.json "| map_3 | 56 | 2 | 0 | 2 | 1 | 2 | 4 |"
report bad.json "$(played map_2 56 3 timeout '["player 1 (fossil) sent no wave"]')"
check "a broken rule" 1 bad.json "map_2 56 seed 3: player 1 (fossil) sent no wave"
report refused56.json "$(refused kestrel_flats 56 4),$(played kestrel_flats 56 5 timeout '[]')"
check "refused at 56" 1 refused56.json "kestrel_flats 56: 1 maps refused"
report refused48.json "$(refused kestrel_flats 48 4),$(played kestrel_flats 48 5 timeout '[]')"
check "refused at 48 counts only" 0 refused48.json "| kestrel_flats | 48 | 2 | 1 | 1 | 0 | 1 | 2 |"
check "missing report" 2 nothing.json "cannot read"
printf 'not json' >"$work/broken.json"
check "malformed report" 2 broken.json "cannot read"
if [ "$fails" -ne 0 ]; then
  echo "test-ai-generated-report: $fails failed"
  exit 1
fi
echo "test-ai-generated-report: all passed"
