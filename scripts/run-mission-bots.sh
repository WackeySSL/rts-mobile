#!/usr/bin/env bash
# Plays every mission's bot (plan row P718): each mission of data/missions/catalog.tres with its
# bot tests/missions/bots/<id>.tres, on the mission's own seed and seeds 1..N, under the GDScript
# sim and, when the native library loads, the native one too, through the clear harness
# (tests/missions/support/mission_harness.gd), entered through tests/missions/run_mission_bots.gd.
# Writes the report JSON; scripts/ci/mission-report.py turns it into the table and the verdict.
# GitHub Actions only (.github/workflows/missions.yml): never in a session (CLAUDE.md, Token budget).
# Usage: bash scripts/run-mission-bots.sh --report PATH [--seeds N] [--ticks T]
#   --report PATH  the report JSON (parent folders are made; relative to the repository root)
#   --seeds N      seeds 1..N besides each mission's own (default 2)
#   --ticks T      the cap per run (default 18000, 20 minutes)
# Env:   GODOT=<binary> (default: godot); GITHUB_SHA is stored in the report as `commit`.
# Exit:  0 every run played (a lost or stalled run included: the report judges it)
#        1 Godot failed, wrote an error, or the OK line is missing
#        2 a bad flag or value
#        3 Godot missing
set -euo pipefail
cd "$(dirname "${BASH_SOURCE[0]}")/.."
ROOT="$(pwd -P)"
GODOT="${GODOT:-godot}"
ENTRY="res://tests/missions/run_mission_bots.gd"
PREFIX="mission-bots: "
report=""
args=()
while [ $# -gt 0 ]; do
  case "$1" in
    --report | --seeds | --ticks)
      if [ $# -lt 2 ] || [ -z "$2" ]; then
        echo "run-mission-bots: $1 needs a value" >&2
        exit 2
      fi
      case "$1" in
        --report) report="$2" ;;
        *)
          case "$2" in
            *[!0-9]* | 0* | ??????????*)
              echo "run-mission-bots: $1 must be a positive integer, got '$2'" >&2
              exit 2
              ;;
          esac
          args+=("$1" "$2")
          ;;
      esac
      shift 2
      ;;
    *)
      echo "run-mission-bots: unknown argument '$1'" >&2
      exit 2
      ;;
  esac
done
if [ -z "$report" ]; then
  echo "usage: bash scripts/run-mission-bots.sh --report PATH [--seeds N] [--ticks T]" >&2
  exit 2
fi
if ! command -v "$GODOT" >/dev/null 2>&1; then
  echo "run-mission-bots: GODOT MISSING: '$GODOT' is not on PATH (set GODOT=/path/to/godot)" >&2
  exit 3
fi
mkdir -p "$(dirname "$report")"
report_abs="$(cd "$(dirname "$report")" && pwd -P)/$(basename "$report")"
case "$report_abs" in
  "$ROOT/build"/*) : >"$ROOT/build/.gdignore" ;; # Godot must not import the report.
esac
rm -f "$report_abs"

log="$(mktemp -t mission-bots.XXXXXX)"
trap 'rm -f "$log"' EXIT
fail() {
  tail -n 20 "$log" >&2
  echo "run-mission-bots: $1" >&2
  exit 1
}
# The class cache the entry resolves class_name through is made by an import (as run-sim-smoke.sh).
bash scripts/seed-extension-list.sh
"$GODOT" --headless --path . --import >"$log" 2>&1 || fail "the import failed"
set +e
"$GODOT" --headless --path . -s "$ENTRY" -- --report "$report_abs" "${args[@]}" 2>&1 |
  tee "$log" | grep --line-buffered "^$PREFIX"
code="${PIPESTATUS[0]}"
set -e
[ "$code" -eq 0 ] || fail "Godot exited with code $code"
if grep -E 'SCRIPT ERROR|^ERROR:|Parse Error' "$log" >&2; then
  fail "Godot wrote errors (above)"
fi
grep -q "^${PREFIX}OK, " "$log" || fail "the OK line is missing: the run did not finish"
[ -s "$report_abs" ] || fail "no report at $report_abs"
