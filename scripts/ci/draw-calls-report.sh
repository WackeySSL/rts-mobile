#!/usr/bin/env bash
# The draw-call lines of CI's report (plan row P780, ADR 0059 section 4), report only: the perf
# arena's draw calls on a real renderer (xvfb-run, the Compatibility renderer on the machine's Mesa),
# p95 and max over FRAMES frames, the card hidden, for the seed-42 arena, the base arena, the
# air arena and the support arena, each with effects full and reduced (tools/capture/draw_calls.tscn), beside PerfBases'
# forecast. A count, not a timing. Mesa is not the phone's driver: the phone card is the gate.
# Printed as markdown, and appended to $GITHUB_STEP_SUMMARY when set.
# Usage: bash scripts/ci/draw-calls-report.sh
# Env:   GODOT=<binary> (default: godot), XVFB_RUN=<binary> (default: xvfb-run),
#        DRAW_CALLS_FRAMES=<frames per run> (default 300), DRAW_CALLS_TIMEOUT=<seconds per run> (300)
# Exit:  0 every run printed its line
#        1 a run printed no draw_calls line (its log is printed)
#        3 Godot, xvfb-run or timeout is missing (a missing tool: nothing is mocked)
set -euo pipefail
cd "$(dirname "${BASH_SOURCE[0]}")/../.."

GODOT="${GODOT:-godot}"
XVFB_RUN="${XVFB_RUN:-xvfb-run}"
FRAMES="${DRAW_CALLS_FRAMES:-300}"
TIMEOUT="${DRAW_CALLS_TIMEOUT:-300}"
for tool in "$GODOT" "$XVFB_RUN" timeout; do
  if ! command -v "$tool" >/dev/null 2>&1; then
    echo "draw-calls-report: '$tool' is missing (xvfb-run comes with the xvfb package)" >&2
    exit 3
  fi
done

bash scripts/seed-extension-list.sh >/dev/null
"$GODOT" --headless --path . --import >/dev/null 2>&1

log="$(mktemp)"
trap 'rm -f "$log"' EXIT
lines=()
for arena in units bases air support; do
  for look in full reduced; do
    flag=()
    if [ "$look" = reduced ]; then
      flag=(--reduced)
    fi
    timeout "$TIMEOUT" "$XVFB_RUN" -a "$GODOT" --rendering-driver opengl3 --resolution 1280x720 \
      --path . res://tools/capture/draw_calls.tscn -- --report "--arena=$arena" \
      "--frames=$FRAMES" "${flag[@]}" >"$log" 2>&1 || true
    line="$(grep -m 1 '^draw_calls: ' "$log" || true)"
    if [ -z "$line" ]; then
      echo "draw-calls-report: no draw_calls line for arena $arena, effects $look (log below)" >&2
      cat "$log" >&2
      exit 1
    fi
    lines+=("- ${line#draw_calls: }")
  done
done

report="$(
  echo "### Draw calls on Mesa (P780, report only; the phone card is the gate)"
  printf '%s\n' "${lines[@]}"
)"
echo "$report"
if [ -n "${GITHUB_STEP_SUMMARY:-}" ]; then
  printf '%s\n' "$report" >>"$GITHUB_STEP_SUMMARY"
fi
