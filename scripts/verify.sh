#!/usr/bin/env bash
# Full verification for rts-mobile: native build, format, lint, import, tests, C++ format, smoke.
# Prints a VERIFY SUMMARY block and exits 0 only when everything is GREEN.
# Godot can exit 0 after runtime script errors, so the combined log is scanned as well.
# Usage: bash scripts/verify.sh              the full run (what a developer runs)
#        bash scripts/verify.sh --no-tests   everything except the gdUnit4 suites (CI job "checks")
#        bash scripts/verify.sh --shard I/N  native build, import, shard I of N of the gdUnit4 suites and the
#                                            error scan, no format, lint, C++ format or smoke (CI "tests" shards)
# On a Mac (row 287) the native build and the gdUnit4 suites are not run (there is no kernels library for its editor): it is
# the format, lint, import, C++ format and smoke part, on the GDScript twins, and the summary says so. --shard is refused.
# CI runs the two partial modes in parallel jobs; together they are the full run (CI follow-up #87).
set -uo pipefail
cd "$(git rev-parse --show-toplevel)" || exit 2

RUN_STATIC=1
RUN_TESTS=1
RUN_SMOKE=1
SHARD=""
case "${1:-}" in
  "") ;;
  --no-tests)
    [ $# -eq 1 ] || { echo "usage: verify.sh [--no-tests | --shard I/N]" >&2; exit 2; }
    RUN_TESTS=0
    ;;
  --shard)
    [ $# -eq 2 ] || { echo "usage: verify.sh [--no-tests | --shard I/N]" >&2; exit 2; }
    SHARD="$2"
    RUN_STATIC=0
    RUN_SMOKE=0
    ;;
  *)
    echo "usage: verify.sh [--no-tests | --shard I/N]" >&2
    exit 2
    ;;
esac

if ! command -v godot >/dev/null 2>&1; then
  echo "GODOT MISSING: no 'godot' on PATH in this session."
  echo "Push the branch and verify through CI instead: gh run watch"
  exit 3
fi

# shellcheck source=scripts/ci/host-tools.sh
. scripts/ci/host-tools.sh
if [ "$HOST_OS" = Darwin ]; then
  [ -z "$SHARD" ] || { echo "verify: a Mac cannot run the test shards (no C++ kernels library for its editor): CI runs them" >&2; exit 2; }
  RUN_TESTS=0
fi
LOG="$(mktemp -t verify.XXXXXX)"
FAILED=()
SMOKE_SECS=""

run_step() {
  local name="$1"
  shift
  echo "::: ${name}"
  if ! "$@" 2>&1 | tee -a "$LOG"; then
    FAILED+=("$name")
  fi
}

# Native kernels (ADR 0013 section 10): build first (a missing tool is RED, never a skip), seed
# before the import, C++ format after the tests.
if [ "$HOST_OS" = Darwin ]; then
  echo "::: native build not run (a Mac has no kernels library for its editor; the GDScript twins run instead)"
else
  run_step "native build (build-native.sh)" bash scripts/build-native.sh
fi

GD_DIRS=()
for d in game tests scenes; do
  if [ -d "$d" ]; then GD_DIRS+=("$d"); fi
done

if [ "$RUN_STATIC" -eq 1 ] && [ ${#GD_DIRS[@]} -gt 0 ]; then
  if command -v gdformat >/dev/null 2>&1 && command -v gdlint >/dev/null 2>&1; then
    run_step "format (gdformat --check)" gdformat --check "${GD_DIRS[@]}"
    run_step "lint (gdlint)" gdlint "${GD_DIRS[@]}"
  else
    echo "gdtoolkit missing: pip install 'gdtoolkit==4.5.0'"
    FAILED+=("gdtoolkit missing")
  fi
fi

# The pre-render post's tests need them; the checks job (--no-tests) runs no suite and has no Python pins.
if [ "$RUN_TESTS" -eq 1 ] && ! python3 -I -c 'import numpy, PIL' >/dev/null 2>&1; then
  echo "numpy or Pillow missing: python3 -m pip install -r tools/prerender/requirements.txt"
  FAILED+=("numpy or Pillow missing")
fi

run_step "seed extension list" bash scripts/seed-extension-list.sh
run_step "import" godot --headless --path . --import

if [ "$RUN_TESTS" -eq 0 ]; then
  if [ "$HOST_OS" = Darwin ]; then echo "::: unit tests not run on a Mac (CI runs them)"; else echo "::: unit tests skipped (--no-tests)"; fi
elif [ -f scripts/run-tests.sh ]; then
  if [ -n "$SHARD" ]; then
    # CI shards only: Godot --verbose names what the exit check finds (see run-tests.sh); job-summary.sh shows it.
    run_step "unit tests (gdUnit4, shard ${SHARD})" env RUN_TESTS_SKIP_IMPORT=1 RUN_TESTS_VERBOSE_EXIT=1 bash scripts/run-tests.sh --shard "$SHARD"
  else
    run_step "unit tests (gdUnit4)" env RUN_TESTS_SKIP_IMPORT=1 bash scripts/run-tests.sh
  fi
else
  echo "scripts/run-tests.sh is missing (created in Phase 0)"
  FAILED+=("run-tests.sh missing")
fi

if [ "$RUN_STATIC" -eq 1 ]; then
  run_step "C++ format (clang-format)" bash scripts/ci/check-cpp-format.sh
fi

if [ "$RUN_SMOKE" -eq 0 ]; then
  echo "::: sim smoke skipped (a shard run; the checks job runs it)"
elif [ -f scripts/run-sim-smoke.sh ]; then
  SMOKE_START=$SECONDS
  run_step "sim smoke (3 seeded AI-vs-AI matches)" env RUN_SIM_SMOKE_SKIP_IMPORT=1 bash scripts/run-sim-smoke.sh --matches 3
  SMOKE_SECS=$((SECONDS - SMOKE_START))
else
  echo "::: sim smoke skipped (scripts/run-sim-smoke.sh not created yet)"
fi

# Godot errors that did not change any exit code.
PATTERN='SCRIPT ERROR|^ERROR:|Parse Error'
ALLOW="$(mktemp -t allow.XXXXXX)"
if [ -f scripts/verify-allowlist.txt ]; then
  grep -v -E '^[[:space:]]*(#|$)' scripts/verify-allowlist.txt > "$ALLOW" || true
fi
ALLOW_VALID=1
if [ -s "$ALLOW" ]; then
  # An invalid extended regex makes grep -f exit 2 with no output, which would hide every error
  # below. Compile the entries once against empty input: 0 or 1 is fine, anything else is not.
  ALLOW_RC=0
  grep -E -f "$ALLOW" /dev/null >/dev/null || ALLOW_RC=$?
  if [ "$ALLOW_RC" -gt 1 ]; then
    ALLOW_VALID=0
    echo "scripts/verify-allowlist.txt contains an invalid extended regex (grep exit $ALLOW_RC)"
    FAILED+=("invalid regex in scripts/verify-allowlist.txt")
  elif printf '\n' | grep -q -E -f "$ALLOW"; then
    # An entry that matches the empty string (a*, x?, .*, or foo| in GNU grep) matches every line.
    ALLOW_VALID=0
    echo "scripts/verify-allowlist.txt has an entry that matches an empty line and would hide every error"
    FAILED+=("allowlist entry matches everything in scripts/verify-allowlist.txt")
  fi
fi
if [ -s "$ALLOW" ] && [ "$ALLOW_VALID" -eq 1 ]; then
  ERRORS="$(grep -E "$PATTERN" "$LOG" | without_mac_kernel_errors | grep -v -E -f "$ALLOW" || true)"
else
  ERRORS="$(grep -E "$PATTERN" "$LOG" | without_mac_kernel_errors || true)"
fi
rm -f "$ALLOW"
if [ -n "$ERRORS" ]; then
  FAILED+=("godot errors in log")
  echo "$ERRORS" | head -n 20
fi

echo "===== VERIFY SUMMARY ====="
echo "godot:  $(godot --version 2>/dev/null | head -n 1)"
DIRTY=""
if ! git diff --quiet 2>/dev/null; then DIRTY=" (+ uncommitted changes)"; fi
echo "commit: $(git rev-parse --short HEAD 2>/dev/null)${DIRTY}"
if [ -n "$SHARD" ]; then echo "shard:  ${SHARD} (gdUnit4 suites only; format, lint, C++ format and smoke run in the checks job)"; fi
if [ "$HOST_OS" = Darwin ]; then
  echo "mac:    NOT the full check: no native build and no unit tests on a Mac. CI runs both."
elif [ "$RUN_TESTS" -eq 0 ]; then echo "tests:  not run here (--no-tests; the shard jobs run them)"; fi
if [ -n "$SMOKE_SECS" ]; then echo "smoke:  ${SMOKE_SECS} s (run-sim-smoke.sh --matches 3)"; fi
if [ ${#FAILED[@]} -eq 0 ]; then
  echo "RESULT: GREEN"
  rm -f "$LOG"
  exit 0
fi
for f in "${FAILED[@]}"; do echo "FAILED: $f"; done
echo "full log: $LOG"
exit 1
