#!/usr/bin/env bash
# Offline tests of scripts/ci/mission-report.py (plan row P718) on hand-made reports: an all-won
# report passes with its table; a loss, a stall, a mission with no bot and two implementations that
# disagree are each a problem (exit 1); a missing or malformed report is exit 2.
# Usage: bash scripts/ci/test-mission-report.sh   (ci.yml's checks job; test_ci_mission_bots.gd)
set -euo pipefail
cd "$(dirname "${BASH_SOURCE[0]}")/../.."
work="$(mktemp -d)"
trap 'rm -rf "$work"' EXIT
fails=0
run() { python3 -I scripts/ci/mission-report.py "$@"; }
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
report() { # file, runs JSON
  printf '{"schema":1,"commit":"abc1234","ticks":18000,"tick_rate":15,"runs":[%s]}' "$2" >"$work/$1"
}
win() { printf '{"mission":"%s","seed":%d,"impl":"%s","end":"win","ticks":%d,"winner":1,"par":%d}' "$@"; }

report won.json "$(win c1m1 1 gdscript 2700 0),$(win c1m1 1 native 2700 0),$(win c1m2 2 gdscript 4500 4800)"
check "all won" 0 won.json "| c1m1 | 2 | 2 | 0 | 0 | 3:00 | 3:00 | - |"
check "par shown" 0 won.json "| c1m2 | 1 | 1 | 0 | 0 | 5:00 | 5:00 | 5:20 |"
check "the verdict line" 0 won.json "Every run won, and the implementations agree."
cmp -s "$work/out.md" "$work/stdout" || { echo "FAIL: --out differs from stdout"; fails=$((fails + 1)); }

report loss.json "$(win c1m1 1 gdscript 2700 0),"'{"mission":"c1m1","seed":2,"impl":"gdscript","end":"loss","ticks":900,"winner":2,"par":0}'
check "a loss" 1 loss.json "c1m1: loss on seed 2 (gdscript, 1:00)"
check "a loss counts" 1 loss.json "| c1m1 | 2 | 1 | 1 | 0 |"

report stall.json '{"mission":"c1m6","seed":7,"impl":"native","end":"stall","ticks":18000,"winner":0,"par":0}'
check "a stall" 1 stall.json "c1m6: stall on seed 7 (native, 20:00)"
check "no win shows dashes" 1 stall.json "| c1m6 | 1 | 0 | 0 | 1 | - | - | - |"

report nobot.json '{"mission":"c2m1","end":"no bot","par":0}'
check "no bot" 1 nobot.json "c2m1: no bot"

report split.json "$(win c1m3 7 gdscript 3000 0),$(win c1m3 7 native 3015 0)"
check "the implementations disagree" 1 split.json "c1m3: the implementations disagree on seed 7"

check "a missing report" 2 none.json "cannot read"
echo '{"runs": [' >"$work/bad.json"
check "a malformed report" 2 bad.json "cannot read"
code=0
run >/dev/null 2>&1 || code=$?
[ "$code" -eq 2 ] && echo "ok: no argument" || { echo "FAIL: no argument (exit $code)"; fails=$((fails + 1)); }

[ "$fails" -eq 0 ] || { echo "test-mission-report: $fails failed"; exit 1; }
echo "test-mission-report: OK"
