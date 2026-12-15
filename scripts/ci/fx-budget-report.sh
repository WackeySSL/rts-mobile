#!/usr/bin/env bash
# The FX budget lines of CI's report (plan row P780, ADR 0059 section 4), report only: the FX page's
# size and memory and the flipbooks' raw bytes (tools/capture/fx_budget.tscn), and the web build's
# index.wasm and index.pck bytes. Printed as markdown, and appended to $GITHUB_STEP_SUMMARY when set.
# The phone card (frame time, draw calls) is Michael's: this prints no verdict on those.
# Usage: bash scripts/ci/fx-budget-report.sh [--web DIR]   (DIR: an export-web.sh output, build/web)
# Env:   GODOT=<binary> (default: godot)
# Exit:  0 the lines were printed
#        1 a flipbook strip was left out of the page or the strips pass 3.4 MiB raw
#        2 a bad argument, or --web names a directory without index.wasm and index.pck
#        3 Godot is missing (a missing tool: nothing is mocked)
set -euo pipefail
cd "$(dirname "${BASH_SOURCE[0]}")/../.."

GODOT="${GODOT:-godot}"
web=""
while [ "$#" -gt 0 ]; do
  case "$1" in
    --web)
      [ "$#" -ge 2 ] || { echo "fx-budget-report: --web needs a directory" >&2; exit 2; }
      web="$2"
      shift 2
      ;;
    *)
      echo "fx-budget-report: unknown argument '$1'" >&2
      exit 2
      ;;
  esac
done
if ! command -v "$GODOT" >/dev/null 2>&1; then
  echo "fx-budget-report: '$GODOT' is missing" >&2
  exit 3
fi
if [ -n "$web" ] && { [ ! -s "$web/index.wasm" ] || [ ! -s "$web/index.pck" ]; }; then
  echo "fx-budget-report: $web has no index.wasm or index.pck (run scripts/export-web.sh first)" >&2
  exit 2
fi

log="$(mktemp)"
trap 'rm -f "$log"' EXIT
status=0
"$GODOT" --headless --path . res://tools/capture/fx_budget.tscn -- --report >"$log" 2>&1 || status=$?
lines="$(grep '^fx_budget: ' "$log" || true)"
if [ -z "$lines" ]; then
  echo "fx-budget-report: the tool printed no fx_budget line (log below)" >&2
  cat "$log" >&2
  exit 1
fi

report="$(
  echo "### FX budget (P780, report only)"
  sed 's/^fx_budget: /- /' <<<"$lines"
  if [ -n "$web" ]; then
    echo "- web build: index.wasm $(wc -c <"$web/index.wasm" | tr -d ' ') bytes, index.pck $(wc -c <"$web/index.pck" | tr -d ' ') bytes"
  fi
)"
echo "$report"
if [ -n "${GITHUB_STEP_SUMMARY:-}" ]; then
  printf '%s\n' "$report" >>"$GITHUB_STEP_SUMMARY"
fi
exit "$status"
