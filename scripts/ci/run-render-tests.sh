#!/usr/bin/env bash
# The render tests (ADR 0053 section 9, plan rows P644a and P769): scripts that need a real renderer,
# run under xvfb-run with the Compatibility renderer (`--rendering-driver opengl3`) on the machine's
# Mesa. Every tests/render/render_<name>.gd runs, one Godot each, in name order, with -s; where a
# render_<name>.tscn exists, that scene runs instead, as the main scene, so the autoloads are up
# (P741: a test whose classes name an autoload, which -s does not load). A script prints
# "render_<name>: renderer opengl3" once it knows it draws on a real renderer and ends with
# "render_<name>: OK <n> cases". A script's n must reach its floor: FLOORS below, else 1 (the team
# recolour's 9 since P644a). Like the sanitizer harness (ADR 0013 section 10) it runs in CI only;
# verify.sh does not call it, because gdUnit4 runs under the dummy display server, which cannot draw.
# Locally: bash scripts/ci/run-render-tests.sh      Shell test: bash scripts/ci/test-run-render-tests.sh
# Usage: bash scripts/ci/run-render-tests.sh
# Env:   GODOT=<binary> (default: godot), XVFB_RUN=<binary> (default: xvfb-run),
#        RENDER_TEST_TIMEOUT=<seconds per script> (default 300)
# Exit:  0 every script passed every case, on a real renderer
#        1 a case failed, or a script hit a script error or exited non-zero
#        3 Godot, xvfb-run or timeout is missing (a missing tool: nothing is mocked, the row stops there)
#        4 no render script, or a script ended without its "OK <n> cases" line, printed fewer cases
#          than its floor, ran on no renderer, or timed out
set -euo pipefail
cd "$(dirname "${BASH_SOURCE[0]}")/../.."

GODOT="${GODOT:-godot}"
XVFB_RUN="${XVFB_RUN:-xvfb-run}"
TIMEOUT="${RENDER_TEST_TIMEOUT:-300}"
# The fewest cases a script may report, by its name; a script not listed needs 1.
declare -A FLOORS=([render_team_recolour]=9 [render_wall_pieces]=4 [render_wall_dim]=18 [render_strike_marker]=48)

for tool in "$GODOT" "$XVFB_RUN" timeout; do
  if ! command -v "$tool" >/dev/null 2>&1; then
    echo "run-render-tests: '$tool' is missing (xvfb-run comes with the xvfb package)" >&2
    exit 3
  fi
done

# One entry per name: its scene when it has one, else its script.
mapfile -t scripts < <(
  find tests/render -maxdepth 1 -type f \( -name 'render_*.gd' -o -name 'render_*.tscn' \) |
    sed 's/\.\(gd\|tscn\)$//' | LC_ALL=C sort -u
)
if [ "${#scripts[@]}" -eq 0 ]; then
  echo "run-render-tests: no tests/render/render_*.gd or render_*.tscn" >&2
  exit 4
fi

# The class cache and the imported fixtures must exist before a script can name a class.
bash scripts/seed-extension-list.sh >/dev/null
"$GODOT" --headless --path . --import >/dev/null 2>&1

log="$(mktemp)"
trap 'rm -f "$log"' EXIT
total=0
for stem in "${scripts[@]}"; do
  name="$(basename "$stem")"
  floor="${FLOORS[$name]:-1}"
  target=(-s "res://${stem}.gd")
  if [ -f "${stem}.tscn" ]; then
    target=("res://${stem}.tscn")
  fi
  status=0
  timeout "$TIMEOUT" "$XVFB_RUN" -a "$GODOT" --path . --rendering-driver opengl3 \
    --rendering-method gl_compatibility "${target[@]}" >"$log" 2>&1 || status=$?
  grep -a "^${name}:" "$log" || true
  if [ "$status" -eq 124 ]; then
    echo "run-render-tests: $name timed out after ${TIMEOUT}s" >&2
    exit 4
  fi
  if grep -aq 'SCRIPT ERROR' "$log"; then
    grep -a -B1 -A4 'SCRIPT ERROR' "$log" >&2
    exit 1
  fi
  if [ "$status" -ne 0 ]; then
    echo "run-render-tests: $name exited with $status" >&2
    exit 1
  fi
  if ! grep -aq "^${name}: renderer opengl3" "$log"; then
    echo "run-render-tests: $name printed no opengl3 renderer line (no real renderer)" >&2
    exit 4
  fi
  cases="$(grep -a "^${name}: OK [0-9][0-9]* cases\$" "$log" | tail -n 1 | sed 's/.* OK \([0-9]*\) cases$/\1/' || true)"
  if [ -z "$cases" ]; then
    echo "run-render-tests: $name printed no 'OK <n> cases' line" >&2
    exit 4
  fi
  if [ "$cases" -lt "$floor" ]; then
    echo "run-render-tests: $name ran $cases cases, fewer than its floor of $floor" >&2
    exit 4
  fi
  total=$((total + cases))
done
echo "run-render-tests: OK ${#scripts[@]} scripts, $total cases"
