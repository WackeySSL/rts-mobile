#!/usr/bin/env bash
# Offline tests of scripts/ci/ai-generated-report.py (plan row P697) on hand-made reports: an
# all-passed report passes with its table and its pass ticks; a match with a problem (never met,
# or met after the bar), and a refused map at size 56, are each a problem (exit 1); a refused map
# at size 48 is counted and passes; a missing or malformed report is exit 2; the dock walk column
# (P697g-0) is the lower median of the sides' walks.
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
  printf '{"schema":1,"commit":"abc1234","impl":"native","ticks":9000,"tick_rate":15,"matches":[%s]}' "$2" >"$work/$1"
}
player() { printf '{"player":%d,"stall_attacks":%d,"stall_scouts":%d}' "$@"; }
played() { # type, size, seed, end, problems JSON, pass tick
  printf '{"type":"%s","size":%d,"seed":%d,"refused":false,"end":"%s","problems":%s,"pass_tick":%d,"players":[%s,%s]}' \
    "$1" "$2" "$3" "$4" "$5" "$6" "$(player 1 1 0)" "$(player 2 0 2)"
}
refused() { printf '{"type":"%s","size":%d,"seed":%d,"refused":true,"problems":[]}' "$@"; }

report good.json "$(played map_3 56 1 timeout '[]' 4800),$(played map_3 56 2 victory '[]' 5100),$(played map_3 56 3 timeout '[]' 4500)"
check "all passed" 0 good.json "| map_3 | 56 | 3 | 0 | 3 | 4800 | 5100 | 0 | 1 | 3 | 6 |"
check "the bars" 0 good.json "judged at tick 7500, a generated map's first wave at tick 8115 (the all-in) and its first kill by the match end."
# The dock walk (P697g-0): the lower median of the sides' walks, a side with none (-1) left out;
# a report from before the column (no `dock_walk`) shows "-".
walker() { printf '{"player":%d,"stall_attacks":0,"stall_scouts":0,"dock_walk":%d}' "$@"; }
walked() { # seed, walk of player 1, walk of player 2
  printf '{"type":"map_2","size":56,"seed":%d,"refused":false,"end":"timeout","problems":[],"pass_tick":5000,"players":[%s,%s]}' \
    "$1" "$(walker 1 "$2")" "$(walker 2 "$3")"
}
report walk.json "$(walked 1 140 -1),$(walked 2 90 300),$(walked 3 200 60)"
check "the dock walk" 0 walk.json "| map_2 | 56 | 3 | 0 | 3 | 5000 | 5000 | 0 | 0 | 0 | 0 | 140 |"
check "no dock walk" 0 good.json "| map_3 | 56 | 3 | 0 | 3 | 4800 | 5100 | 0 | 1 | 3 | 6 | - |"
report bad.json "$(played map_2 56 3 timeout '["player 1 (fossil) sent no wave by tick 7500"]' -1)"
check "a broken rule" 1 bad.json "map_2 56 seed 3: player 1 (fossil) sent no wave by tick 7500"
check "a never" 1 bad.json "| map_2 | 56 | 1 | 0 | 0 | - | - | 1 |"
report late.json "$(played authored 64 1 timeout '["player 2 (renew) sent no wave by tick 7500"]' 7800)"
check "met after the bar" 1 late.json "| authored | 64 | 1 | 0 | 0 | 7800 | 7800 | 0 |"
report refused56.json "$(refused kestrel_flats 56 4),$(played kestrel_flats 56 5 timeout '[]' 5000)"
check "refused at 56" 1 refused56.json "kestrel_flats 56: 1 maps refused"
report refused48.json "$(refused kestrel_flats 48 4),$(played kestrel_flats 48 5 timeout '[]' 5000)"
check "refused at 48 counts only" 0 refused48.json "| kestrel_flats | 48 | 2 | 1 | 1 | 5000 | 5000 | 0 | 0 | 1 | 2 |"
check "missing report" 2 nothing.json "cannot read"
printf 'not json' >"$work/broken.json"
check "malformed report" 2 broken.json "cannot read"
if [ "$fails" -ne 0 ]; then
  echo "test-ai-generated-report: $fails failed"
  exit 1
fi
echo "test-ai-generated-report: all passed"
