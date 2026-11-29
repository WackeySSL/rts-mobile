#!/usr/bin/env bash
# The render tests (ADR 0053 section 9, plan row P644a): scripts that need a real renderer, run under
# xvfb-run with the Compatibility renderer (`--rendering-driver opengl3`) on the machine's Mesa.
# Today there is one: tests/render/render_team_recolour.gd, the team recolour's shader against its
# GDScript twin on the committed fixtures, at most 1/255 a channel. Like the sanitizer harness (ADR 0013
# section 10) it runs in CI only; verify.sh does not call it, because gdUnit4 runs under the dummy
# display server, which cannot draw. Locally: bash scripts/ci/run-render-tests.sh
# Usage: bash scripts/ci/run-render-tests.sh
# Env:   GODOT=<binary> (default: godot), RENDER_TEST_TIMEOUT=<seconds> (default 300)
# Exit:  0 every case passed, on a real renderer
#        1 a case failed, or the script hit a script error
#        3 Godot, xvfb-run or timeout is missing (a missing tool: nothing is mocked, the row stops there)
#        4 the script ended without its "OK <n> cases" line, or ran on no renderer, or timed out
set -euo pipefail
cd "$(dirname "${BASH_SOURCE[0]}")/../.."

GODOT="${GODOT:-godot}"
TIMEOUT="${RENDER_TEST_TIMEOUT:-300}"
SCRIPT="res://tests/render/render_team_recolour.gd"
EXPECTED_CASES=9

for tool in "$GODOT" xvfb-run timeout; do
  if ! command -v "$tool" >/dev/null 2>&1; then
    echo "run-render-tests: '$tool' is missing (xvfb-run comes with the xvfb package)" >&2
    exit 3
  fi
done

# The class cache and the imported fixtures must exist before the script can name TeamRecolour.
bash scripts/seed-extension-list.sh >/dev/null
"$GODOT" --headless --path . --import >/dev/null 2>&1

log="$(mktemp)"
trap 'rm -f "$log"' EXIT
status=0
timeout "$TIMEOUT" xvfb-run -a "$GODOT" --path . --rendering-driver opengl3 --rendering-method gl_compatibility \
  -s "$SCRIPT" >"$log" 2>&1 || status=$?
grep -a '^render_team_recolour:' "$log" || true

if [ "$status" -eq 124 ]; then
  echo "run-render-tests: timed out after ${TIMEOUT}s" >&2
  exit 4
fi
if grep -aq 'SCRIPT ERROR' "$log"; then
  grep -a -B1 -A4 'SCRIPT ERROR' "$log" >&2
  exit 1
fi
if [ "$status" -ne 0 ]; then
  echo "run-render-tests: the script exited with $status" >&2
  exit 1
fi
if ! grep -aq '^render_team_recolour: renderer opengl3' "$log"; then
  echo "run-render-tests: no opengl3 renderer line (the script did not run on a real renderer)" >&2
  exit 4
fi
if ! grep -aq "^render_team_recolour: OK ${EXPECTED_CASES} cases\$" "$log"; then
  echo "run-render-tests: no 'OK ${EXPECTED_CASES} cases' line" >&2
  exit 4
fi
echo "run-render-tests: OK"
