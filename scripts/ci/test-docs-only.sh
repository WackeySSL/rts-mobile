#!/usr/bin/env bash
# Offline test of scripts/ci/docs-only.sh on fixture path lists, plus a guard: every docs file that a test
# opens (a res://docs/... or res://README.md path in tests/) must NOT count as documentation, or a docs-only
# pull request would skip the shard that guards it. ci.yml runs it in the checks job. No network, no Godot.
# Usage: bash scripts/ci/test-docs-only.sh      Exit: 0 all cases pass, 1 a case failed.
set -euo pipefail
repo="$(cd "$(dirname "$0")/../.." && pwd -P)"
script="$repo/scripts/ci/docs-only.sh"
fails=0

# expect <0|1> <description> <path>... : the paths go in one per line.
expect() {
  local want="$1" what="$2" got=0
  shift 2
  printf '%s\n' "$@" | bash "$script" >/dev/null || got=$?
  if [ "$got" -ne "$want" ]; then
    echo "FAIL: $what (exit $got, wanted $want)"
    fails=$((fails + 1))
  fi
}

expect 0 "an ADR" docs/adr/0099-new.md
expect 0 "a plan and a root md" docs/plans/2026-12-01-x.md CLAUDE.md
expect 0 "an agent file" .claude/agents/release-engineer.md
expect 0 "a non-md file under docs/" docs/store/screenshot.png
expect 1 "empty input"
expect 1 "game code" game/sim/world.gd
expect 1 "docs mixed with code" docs/adr/0099-new.md scripts/ci/docs-only.sh
expect 1 "a workflow" .github/workflows/ci.yml
expect 1 "md under tests/" tests/smoke/fixtures/balance_summary_golden.md
expect 1 "md under game/" game/ui/NOTES.md
expect 1 "md under data/" data/NOTES.md
expect 1 "assets CREDITS" assets/CREDITS.md
expect 1 "README read by a test" README.md
expect 1 "HOW_TO_PLAY read by tests" docs/HOW_TO_PLAY.md
expect 1 "GDD read by tests" docs/GDD.md
expect 1 "licence copies read by tests" docs/licenses/godot-4.7.2/LICENSE.txt
expect 1 "an ADR that a test opens" docs/adr/0053-prerendered-terrain-and-buildings.md
expect 1 "a similar ADR number" docs/adr/0053-x.md
expect 1 "a root file that is not md" project.godot
expect 1 "a path that merely contains docs/" game/docs/readme.md

# The run-time scan: a res:// path in any file under tests/ protects that file, a folder path everything
# below it, and a tests/ that cannot be read protects everything (fixture folders, not the real tests/).
fixture="$(mktemp -d)"
trap 'rm -rf "$fixture"' EXIT
mkdir -p "$fixture/tests/a"
printf '%s\n' 'const P: String = "res://docs/store/new-checklist.md"' >"$fixture/tests/a/t.gd"
printf '%s\n' '# reads res://docs/proof/' >"$fixture/tests/a/notes.txt"
scan() { DOCS_ONLY_TESTS_DIR="$fixture/tests" expect "$@"; }
scan 1 "a docs file a fixture test opens" docs/store/new-checklist.md
scan 0 "its neighbour" docs/store/other.md
scan 0 "a longer name with the same start" docs/store/new-checklist.md.bak
scan 1 "a file below a folder a fixture test reads" docs/proof/a/b.png
scan 0 "a folder with the same start" docs/proofs/b.png
scan 1 "the hand list still holds" docs/GDD.md
DOCS_ONLY_TESTS_DIR="$fixture/missing" expect 1 "no tests/ to read" docs/adr/0099-new.md

# Every docs file a test opens is not documentation. Paths are read from the tests as res://<path>.
mapfile -t opened < <(grep -rhoE 'res://(docs/[A-Za-z0-9_./+-]+|README\.md)' "$repo/tests" | sed 's|^res://||' | sort -u)
[ "${#opened[@]}" -gt 0 ] || { echo "FAIL: found no docs path in tests/ (the grep is stale)"; fails=$((fails + 1)); }
for p in "${opened[@]}"; do
  # A folder prefix such as docs/licenses/ only needs a file below it.
  if [ -d "$repo/$p" ]; then p="${p%/}/x"; fi
  expect 1 "tests open $p" "$p"
done
# Plans and the art batches are named in tests without the res:// prefix.
expect 1 "plan named in a test" docs/plans/2026-10-11-phase-2.md
expect 1 "plan named in a test" docs/plans/2026-10-19-portrait.md

if [ "$fails" -ne 0 ]; then
  echo "test-docs-only: $fails case(s) failed"
  exit 1
fi
echo "test-docs-only: ok"
