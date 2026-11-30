#!/usr/bin/env bash
# Offline test of scripts/ci/run-render-tests.sh (P769, P741): it runs every tests/render/render_*.gd, or
# the render_*.tscn of the same name as a scene, holds each
# to its floor of cases, and gives the right exit for a failure, a script error, a missing OK line, a
# missing renderer line and no script at all. A stub Godot plays each render script from a line of
# FAKE_<NAME> (no Godot, no xvfb). ci.yml runs it in the verify job.
# Usage: bash scripts/ci/test-run-render-tests.sh      Exit: 0 all cases pass, 1 a case failed.
set -euo pipefail
repo="$(cd "$(dirname "$0")/../.." && pwd -P)"
root="$(mktemp -d)"
trap 'rm -rf "${root:?}"' EXIT
mkdir -p "$root/scripts/ci" "$root/tests/render" "$root/bin"
cp "$repo/scripts/ci/run-render-tests.sh" "$root/scripts/ci/"
printf '#!/usr/bin/env bash\nexit 0\n' >"$root/scripts/seed-extension-list.sh"
# The stub Godot: the import exits 0; a run of res://tests/render/render_<name>.gd (with -s) or of
# render_<name>.tscn (as the main scene; it says "<name>: stub ran the scene <path>") prints the lines of
# FAKE_<NAME> (upper case, "|" between lines) and exits with FAKE_<NAME>_EXIT (default 0).
cat >"$root/bin/godot" <<'SH'
#!/usr/bin/env bash
script=""
while [ $# -gt 0 ]; do
  if [ "$1" = "-s" ]; then script="$2"; shift
  elif [[ "$1" == res://*.tscn ]]; then script="$1"
  fi
  shift
done
[ -z "$script" ] && exit 0
name="$(basename "$(basename "$script" .gd)" .tscn)"
[[ "$script" == *.tscn ]] && echo "${name}: stub ran the scene $script"
key="FAKE_$(echo "${name#render_}" | tr '[:lower:]' '[:upper:]')"
lines="${!key:-}"
exit_key="${key}_EXIT"
[ -n "$lines" ] && printf '%s\n' "$lines" | tr '|' '\n'
exit "${!exit_key:-0}"
SH
# The stub xvfb-run drops its -a and runs the rest.
printf '#!/usr/bin/env bash\n[ "$1" = "-a" ] && shift\nexec "$@"\n' >"$root/bin/xvfb-run"
chmod +x "$root/bin/godot" "$root/bin/xvfb-run"

failures=0
# Runs the script in the fake repo with the given env and checks its exit and, if given, a line of its output.
check() {
  local label="$1" want="$2" grep_for="$3"
  shift 3
  local out status=0
  out="$(cd "$root" && env PATH="$root/bin:$PATH" GODOT=godot XVFB_RUN=xvfb-run "$@" \
    bash scripts/ci/run-render-tests.sh 2>&1)" || status=$?
  if [ "$status" -ne "$want" ]; then
    echo "FAIL $label: exit $status, want $want"
    printf '%s\n' "$out" | sed 's/^/    /'
    failures=$((failures + 1))
  elif [ -n "$grep_for" ] && ! printf '%s\n' "$out" | grep -qF -- "$grep_for"; then
    echo "FAIL $label: no '$grep_for' in the output"
    printf '%s\n' "$out" | sed 's/^/    /'
    failures=$((failures + 1))
  else
    echo "ok   $label"
  fi
}

recolour_ok="render_team_recolour: renderer opengl3|render_team_recolour: OK 9 cases"
fire_ok="render_fire: renderer opengl3|render_fire: OK 4 cases"

check "no render script" 4 "no tests/render/render_*.gd"
touch "$root/tests/render/render_team_recolour.gd" "$root/tests/render/render_fire.gd"
touch "$root/tests/render/helper.gd"  # Not a render_*.gd: never run.
check "two scripts pass, counted" 0 "OK 2 scripts, 13 cases" \
  FAKE_TEAM_RECOLOUR="$recolour_ok" FAKE_FIRE="$fire_ok"
check "the recolour under its floor of 9" 4 "fewer than its floor of 9" \
  FAKE_TEAM_RECOLOUR="render_team_recolour: renderer opengl3|render_team_recolour: OK 8 cases" \
  FAKE_FIRE="$fire_ok"
check "a new script needs one case" 4 "fewer than its floor of 1" \
  FAKE_TEAM_RECOLOUR="$recolour_ok" FAKE_FIRE="render_fire: renderer opengl3|render_fire: OK 0 cases"
check "a script without its OK line" 4 "render_fire printed no 'OK <n> cases' line" \
  FAKE_TEAM_RECOLOUR="$recolour_ok" FAKE_FIRE="render_fire: renderer opengl3"
check "a script on no renderer" 4 "render_fire printed no opengl3 renderer line" \
  FAKE_TEAM_RECOLOUR="$recolour_ok" FAKE_FIRE="render_fire: OK 4 cases"
check "a script error" 1 "SCRIPT ERROR" \
  FAKE_TEAM_RECOLOUR="$recolour_ok" FAKE_FIRE="SCRIPT ERROR: boom|render_fire: OK 4 cases"
check "a failing script's exit" 1 "render_fire exited with 1" \
  FAKE_TEAM_RECOLOUR="$recolour_ok" FAKE_FIRE="$fire_ok" FAKE_FIRE_EXIT=1
check "another script's OK line does not count" 4 "render_fire printed no 'OK <n> cases' line" \
  FAKE_TEAM_RECOLOUR="$recolour_ok" \
  FAKE_FIRE="render_fire: renderer opengl3|render_team_recolour: OK 9 cases"
wall_ok="render_wall_pieces: renderer opengl3|render_wall_pieces: OK 4 cases"
touch "$root/tests/render/render_wall_pieces.gd" "$root/tests/render/render_wall_pieces.tscn"
check "a scene runs as the main scene, once for its name" 0 "OK 3 scripts, 17 cases" \
  FAKE_TEAM_RECOLOUR="$recolour_ok" FAKE_FIRE="$fire_ok" FAKE_WALL_PIECES="$wall_ok"
check "the scene, not its script with -s" 0 \
  "render_wall_pieces: stub ran the scene res://tests/render/render_wall_pieces.tscn" \
  FAKE_TEAM_RECOLOUR="$recolour_ok" FAKE_FIRE="$fire_ok" FAKE_WALL_PIECES="$wall_ok"
check "the wall pieces under their floor of 4" 4 "fewer than its floor of 4" \
  FAKE_TEAM_RECOLOUR="$recolour_ok" FAKE_FIRE="$fire_ok" \
  FAKE_WALL_PIECES="render_wall_pieces: renderer opengl3|render_wall_pieces: OK 3 cases"
check "a scene on no renderer" 4 "render_wall_pieces printed no opengl3 renderer line" \
  FAKE_TEAM_RECOLOUR="$recolour_ok" FAKE_FIRE="$fire_ok" \
  FAKE_WALL_PIECES="render_wall_pieces: OK 4 cases"
check "a missing tool" 3 "'no_such_godot' is missing" GODOT=no_such_godot

if [ "$failures" -ne 0 ]; then
  echo "test-run-render-tests: $failures case(s) failed"
  exit 1
fi
echo "test-run-render-tests: OK"
