#!/usr/bin/env bash
# The AI on generated maps (plan row P697, ADR 0055 section 15): for each landscape type and size,
# seeds 1..N each make a map through GeneratedMatch (the path P698's skirmish takes) and two Normal
# opponents play it for T ticks, entered through tests/ai/run_generated_ai.tscn. Writes the report
# JSON; scripts/ci/ai-generated-report.py turns it into the table and the verdict.
# GitHub Actions only (.github/workflows/ai-maps.yml): never in a session (CLAUDE.md, Token budget).
# Usage: bash scripts/run-ai-generated.sh --report PATH [--types a,b] [--sizes 48,56] [--seeds N]
#          [--ticks T]
#   --report PATH  the report JSON (parent folders are made; relative to the repository root)
#   --types a,b    landscape types: kestrel_flats, map_2, map_3 (default all three)
#   --sizes 48,56  map sizes: 48, 56, 64 (default 56)
#   --seeds N      seeds 1..N per type and size (default 30)
#   --ticks T      ticks a match (default 9000; the rules are judged at tick 7500)
# Env:   GODOT=<binary> (default: godot); GITHUB_SHA is stored in the report as `commit`.
set -euo pipefail
cd "$(dirname "${BASH_SOURCE[0]}")/.."
ROOT="$(pwd -P)"
GODOT="${GODOT:-godot}"
ENTRY="res://tests/ai/run_generated_ai.tscn"
PREFIX="ai-generated: "
report=""
args=()
while [ $# -gt 0 ]; do
  case "$1" in
    --report | --types | --sizes | --seeds | --ticks)
      if [ $# -lt 2 ] || [ -z "$2" ]; then
        echo "run-ai-generated: $1 needs a value" >&2
        exit 2
      fi
      case "$1" in
        --report) report="$2" ;;
        --types)
          case "$2" in
            *[!a-z0-9_,]*)
              echo "run-ai-generated: --types must be a comma list of type names, got '$2'" >&2
              exit 2
              ;;
          esac
          args+=("$1" "$2")
          ;;
        --sizes)
          case "$2" in
            *[!0-9,]*)
              echo "run-ai-generated: --sizes must be a comma list of 48, 56 or 64, got '$2'" >&2
              exit 2
              ;;
          esac
          args+=("$1" "$2")
          ;;
        *)
          case "$2" in
            *[!0-9]* | 0* | ??????????*)
              echo "run-ai-generated: $1 must be a positive integer, got '$2'" >&2
              exit 2
              ;;
          esac
          args+=("$1" "$2")
          ;;
      esac
      shift 2
      ;;
    *)
      echo "run-ai-generated: unknown argument '$1'" >&2
      exit 2
      ;;
  esac
done
if [ -z "$report" ]; then
  echo "usage: bash scripts/run-ai-generated.sh --report PATH [--types a,b] [--sizes 48,56]" \
    "[--seeds N] [--ticks T]" >&2
  exit 2
fi
if ! command -v "$GODOT" >/dev/null 2>&1; then
  echo "run-ai-generated: GODOT MISSING: '$GODOT' is not on PATH (set GODOT=/path/to/godot)" >&2
  exit 3
fi
mkdir -p "$(dirname "$report")"
report_abs="$(cd "$(dirname "$report")" && pwd -P)/$(basename "$report")"
case "$report_abs" in
  "$ROOT/build"/*) : >"$ROOT/build/.gdignore" ;; # Godot must not import the report.
esac
rm -f "$report_abs"

log="$(mktemp -t ai-generated.XXXXXX)"
trap 'rm -f "$log"' EXIT
fail() {
  tail -n 20 "$log" >&2
  echo "run-ai-generated: $1" >&2
  exit 1
}
# The class cache the entry resolves class_name through is made by an import (as run-sim-smoke.sh).
bash scripts/seed-extension-list.sh
"$GODOT" --headless --path . --import >"$log" 2>&1 || fail "the import failed"
set +e
"$GODOT" --headless --path . "$ENTRY" -- --report "$report_abs" "${args[@]}" 2>&1 |
  tee "$log" | grep --line-buffered "^$PREFIX"
code="${PIPESTATUS[0]}"
set -e
[ "$code" -eq 0 ] || fail "Godot exited with code $code"
if grep -E 'SCRIPT ERROR|^ERROR:|Parse Error' "$log" >&2; then
  fail "Godot wrote errors (above)"
fi
grep -q "^${PREFIX}OK, " "$log" || fail "the OK line is missing: the run did not finish"
[ -s "$report_abs" ] || fail "no report at $report_abs"
