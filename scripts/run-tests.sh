#!/usr/bin/env bash
# Run the gdUnit4 test suites headless. Works from any cwd, locally and in CI.
# Usage: bash scripts/run-tests.sh [gdUnit4 args]   (default: -a res://tests)
# Order: gdUnit4 scans a directory in the order the file system lists it, which differs between
#        machines (P26n2: an exit leak that needs one suite to run before another was green locally
#        and red on CI). So each `-a <directory>` becomes one `-a <script>` per .gd file below it,
#        in byte order of the path (LC_ALL=C), and gdUnit4 runs the suites in the order it is
#        given them. The arguments keep the caller's order; a file, a path that does not exist
#        and every other flag pass as given.
#        --shard I/N (CI follow-up #87, first and alone, no -a with it) runs shard I of N of the suite files
#        that scripts/ci/shard-tests.py assigns by a stable rule; every file is in exactly one shard.
# On a Mac (row 287) there is no kernels library for the editor, and hundreds of cases need it, many through a helper.
#        So a Mac runs only what -a names, says that a suite which needs the library fails there, and refuses a run of
#        everything or of a shard (exit 3). CI is the full run.
# Env:   GODOT=<binary> (default: godot)
#        RUN_TESTS_SKIP_IMPORT=1 skips the import step when the caller just ran it.
#        RUN_TESTS_VERBOSE_EXIT=1 (set by the CI test shards only) runs Godot with --verbose, so that its exit
#        check names what it finds: "Resource still in use: <path> (<Type>)", "Leaked instance: ...", "Orphan ...".
#        The verbose-only noise (every "Loading resource:" / "Completed load for:" line, the "Orphan StringName:"
#        list) is dropped from the console and the log; the unfiltered output stays in reports/gdunit-verbose.log.
#        The lines named above are always kept, and nothing is hidden from verify.sh's error scan. Unset: as before.
# Exit:  0 only if at least one test ran and none failed, errored or leaked orphans.
#        1 no tests ran or results.xml is missing
#        3 Godot, the gdUnit4 addon or the native library is missing (this script does not build), or a full run on a Mac
#        otherwise gdUnit4's own code (100 failures or errors, 101 orphans, 105 script errors)
#        and a last line "run-tests: gdUnit4 exited with code <status> (<what the code means>): <counts>", where the
#        counts are read from gdUnit4's "Overall Summary" line (kept in reports/gdunit-console.log), never from the code.
set -euo pipefail
cd "$(dirname "${BASH_SOURCE[0]}")/.."

GODOT="${GODOT:-godot}"
REPORT_DIR="reports/gdunit" # must be relative: gdUnit4 maps "/abs" to res://abs
RESULTS="${REPORT_DIR}/report_1/results.xml"
CONSOLE="reports/gdunit-console.log" # gdUnit4's console output, beside (not in) the report dir that it numbers

if ! command -v "$GODOT" >/dev/null 2>&1; then
  echo "GODOT MISSING: '$GODOT' is not on PATH (set GODOT=/path/to/godot)." >&2
  exit 3
fi
if [ ! -f addons/gdUnit4/bin/GdUnitCmdTool.gd ]; then
  echo "gdUnit4 missing: addons/gdUnit4 is not vendored." >&2
  exit 3
fi

# The native suites never skip (ADR 0013 section 9): the generated .gdextension and its host library
# must exist. verify.sh builds first.
case "$(uname -m)" in aarch64 | arm64) host_arch="arm64" ;; *) host_arch="x86_64" ;; esac
mac=0
if [ "$(uname -s)" = Darwin ]; then
  mac=1
  if [ $# -eq 0 ] || [ "$1" = "--shard" ]; then
    echo "run-tests: a Mac cannot run the whole suite (no C++ kernels library for its editor): CI runs it. Name a suite: bash scripts/run-tests.sh -a res://tests/<path>.gd" >&2
    exit 3
  fi
  echo "run-tests: on a Mac a suite that needs the C++ kernels library fails; CI's result counts for those."
fi
native_lib="$(sed -n "s|^linux\\.debug\\.${host_arch}[[:space:]]*=[[:space:]]*\"res://\\(.*\\)\"[[:space:]]*\$|\\1|p" native/sim_kernels.gdextension 2>/dev/null | head -n 1 || true)"
if [ "$mac" = 0 ] && { [ -z "$native_lib" ] || [ ! -s "$native_lib" ]; }; then
  echo "NATIVE LIBRARY MISSING: run bash scripts/build-native.sh first" >&2
  exit 3
fi

# The CLI resolves class_name via .godot/global_script_class_cache.cfg. On a fresh
# clone (no .godot/) or after adding a class_name, it fails with "Parse Error" and
# Godot still exits 0, so always refresh the cache first. The extension list is seeded first.
if [ "${RUN_TESTS_SKIP_IMPORT:-0}" != "1" ]; then
  bash scripts/seed-extension-list.sh
  "$GODOT" --headless --path . --import
fi

# Fresh report dir each run; .gdignore keeps Godot from importing report assets.
rm -rf "$REPORT_DIR"
mkdir -p "$REPORT_DIR"
: >reports/.gdignore

ARGS=("$@")
if [ "${ARGS[0]:-}" = "--shard" ]; then
  if [ ${#ARGS[@]} -ne 2 ]; then
    echo "run-tests: --shard I/N takes no other argument (usage: bash scripts/run-tests.sh --shard 2/4)" >&2
    exit 2
  fi
  command -v python3 >/dev/null 2>&1 || { echo "run-tests: python3 is missing (--shard needs it)" >&2; exit 3; }
  shard_spec="${ARGS[1]}"
  shard_files="$(python3 -I scripts/ci/shard-tests.py --shard "$shard_spec")" || exit 2
  ARGS=()
  while IFS= read -r file; do
    [ -z "$file" ] || ARGS+=(-a "res://$file")
  done <<<"$shard_files"
  if [ ${#ARGS[@]} -eq 0 ]; then
    echo "run-tests: shard ${shard_spec} holds no suite file" >&2
    exit 1
  fi
fi
if [ ${#ARGS[@]} -eq 0 ]; then ARGS=(-a res://tests); fi

# Appends `-a <script>` to GD_ARGS for each .gd file below the local directory $1, in byte order of
# the path ($2 is the res:// prefix of the caller's argument, or empty). Like gdUnit4's own scan it
# skips hidden entries, a directory with a .gdignore (reports/ has the one written above) and
# gdUnit4's own bin/ and src/. A script that is no suite is dropped by gdUnit4 when it loads it,
# as in a directory scan.
add_scripts() {
  local file
  [ ! -e "$1/.gdignore" ] || return 0
  while IFS= read -r file; do
    file="${file#./}"
    case "$file" in addons/gdUnit4/bin/* | addons/gdUnit4/src/*) continue ;; esac
    # What names the library or the helper that chooses between it and the twins needs it (tests/sim/support/).
    if [ "$mac" = 1 ] && [[ "${file##*/}" == test_* ]] && grep -Eq 'SimKernels|sim_impls\.gd' "$file"; then
      LEFT_OUT+=("$file")
      continue
    fi
    GD_ARGS+=(-a "$2$file")
  done < <(
    find "$1" -mindepth 1 \
      \( -name '.*' -o \( -type d -exec test -e '{}/.gdignore' ';' \) \) -prune -o \
      -type f -name '*.gd' -print | LC_ALL=C sort
  )
}

GD_ARGS=()
LEFT_OUT=()
i=0
while [ "$i" -lt "${#ARGS[@]}" ]; do
  arg="${ARGS[$i]}"
  i=$((i + 1))
  if { [ "$arg" = "-a" ] || [ "$arg" = "--add" ]; } && [ "$i" -lt "${#ARGS[@]}" ]; then
    path="${ARGS[$i]}"
    i=$((i + 1))
    prefix=""
    case "$path" in res://*) prefix="res://" ;; esac
    dir="${path#res://}"
    dir="${dir%/}"
    if [ -z "$dir" ] && [ -n "$prefix" ]; then dir="."; fi
    if [ -d "$dir" ]; then
      add_scripts "$dir" "$prefix"
    else
      GD_ARGS+=("$arg" "$path")
    fi
  else
    GD_ARGS+=("$arg")
  fi
done

mac_note() { # says what a Mac did not run; also after a red run
  [ ${#LEFT_OUT[@]} -gt 0 ] || return 0
  echo "run-tests: NOT RUN on this Mac: ${#LEFT_OUT[@]} suite files that need the C++ kernels library, which does not exist for the Mac editor (list: $MAC_LIST). CI runs them."
}
MAC_LIST="reports/not-run-on-mac.txt"
rm -f "$MAC_LIST"
if [ ${#LEFT_OUT[@]} -gt 0 ]; then
  printf '%s\n' "${LEFT_OUT[@]}" >"$MAC_LIST"
  if [ ${#GD_ARGS[@]} -eq 0 ]; then
    mac_note >&2
    echo "run-tests: nothing is left to run" >&2
    exit 1
  fi
fi

# Godot's --verbose is for the CI shards (RUN_TESTS_VERBOSE_EXIT=1); the filter keeps the output readable.
# It applies to this run only: the variable is dropped from the environment Godot inherits, so a test
# that starts run-tests.sh itself (tests/project/test_run_tests_order.gd) sees the plain command line.
VERBOSE_EXIT="${RUN_TESTS_VERBOSE_EXIT:-0}"
unset RUN_TESTS_VERBOSE_EXIT
VERBOSE_RAW="reports/gdunit-verbose.log"
GODOT_FLAGS=()
FILTER=(cat)
if [ "$VERBOSE_EXIT" = "1" ]; then
  GODOT_FLAGS=(--verbose)
  # Order matters: the StringName list goes first, then the lines to keep, then the verbose-only noise.
  FILTER=(sed -E
    -e '/^Orphan StringName: /d'
    -e '/still in use|Leaked instance|ObjectDB instances were leaked|Orphan/b'
    -e '/^(Loading resource: |Completed load for: )/d')
  : >"$VERBOSE_RAW"
fi

set +e
"$GODOT" --headless ${GODOT_FLAGS[@]+"${GODOT_FLAGS[@]}"} --path . \
  -s res://addons/gdUnit4/bin/GdUnitCmdTool.gd \
  --ignoreHeadlessMode -c -rd "$REPORT_DIR" -rc 1 ${GD_ARGS[@]+"${GD_ARGS[@]}"} 2>&1 |
  sed -e $'s/\x1b\\[2J//g' -e $'s/\x1b\\[H//g' | # drop gdUnit4's clear-screen codes
  { if [ "$VERBOSE_EXIT" = "1" ]; then tee "$VERBOSE_RAW"; else cat; fi; } |
  "${FILTER[@]}" |
  tee "$CONSOLE"
status=${PIPESTATUS[0]}
set -e

if [ "$status" -ne 0 ]; then
  # The status is gdUnit4's result code, not a count (GdUnitTestSessionRunner: 100 failures or errors, 101 orphans only,
  # 103 headless mode refused, 104 Godot version refused, 105 script errors). The counts are on its "Overall Summary" line,
  # in colour codes that are dropped here.
  case "$status" in
    100) meaning="test failures or errors" ;;
    101) meaning="orphan nodes" ;;
    103) meaning="headless mode not supported" ;;
    104) meaning="Godot version not supported" ;;
    105) meaning="script errors" ;;
    *) meaning="not a test-result code of gdUnit4" ;;
  esac
  counts="$(sed -e $'s/\x1b\\[[0-9;]*m//g' "$CONSOLE" 2>/dev/null |
    sed -n 's/^Overall Summary: \([0-9]*\) test cases | \([0-9]*\) errors | \([0-9]*\) failures | .* | \([0-9]*\) orphans |.*$/\1 test cases, \2 errors, \3 failures, \4 orphans/p' |
    tail -n 1 || true)"
  # gdUnit4 also exits 100 when it rejects its command line, and then no test ran and there is no summary.
  if [ "$status" = 100 ] && [ -z "$counts" ]; then meaning="test failures or errors, or a rejected argument"; fi
  echo "run-tests: gdUnit4 exited with code ${status} (${meaning}): ${counts:-no Overall Summary line in the gdUnit4 output above}" >&2
  mac_note >&2
  exit "$status"
fi
# Exit 0 is also returned when the runner script fails to load or finds no tests.
tests=""
if [ -f "$RESULTS" ]; then
  tests="$(sed -n 's/.*<testsuites [^>]*tests="\([0-9]*\)".*/\1/p' "$RESULTS" | head -n 1)"
fi
if [ -z "$tests" ] || [ "$tests" -eq 0 ]; then
  echo "run-tests: no test cases ran (missing ${RESULTS} or tests=0)" >&2
  exit 1
fi
echo "run-tests: ${tests} test cases passed"
mac_note
