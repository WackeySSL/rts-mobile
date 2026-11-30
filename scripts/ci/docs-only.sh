#!/usr/bin/env bash
# Is a change documentation only? Reads changed paths from stdin, one per line (git diff --name-only),
# and exits 0 when EVERY path is documentation, 1 otherwise (also for empty input: a diff that could not
# be read is never "docs only"). ci.yml's "changes" job calls it; heavy jobs run unless it exits 0.
#
# Documentation is:
#   - anything under docs/,
#   - a *.md file in the repository root (CLAUDE.md, ...),
#   - a *.md file under .claude/ (agent and skill text).
# Documentation files that tests read are NOT documentation here, because skipping the shards would
# stop those suites from guarding them. They are found two ways:
#   - at run time, every res://docs/... and res://README.md path written anywhere under tests/ (a file
#     is protected exactly, a folder with everything below it), so a new test that opens a docs file
#     protects it without an edit here;
#   - by hand (READ_BY_TESTS), the docs that tests name without res:// or build from pieces:
#     README.md, docs/GDD.md, docs/HOW_TO_PLAY.md, docs/art/, docs/balance/, docs/licenses/, the two
#     docs/plans/ files and the three ADRs that tests open.
# When tests/ cannot be read nothing counts as documentation. Markdown under game/, data/, tests/,
# assets/, addons/, native/, tools/ and scripts/ is never documentation (assets/CREDITS.md, STYLE.md
# and the licence texts are read by tests too).
# scripts/ci/test-docs-only.sh fails when a test opens a docs file that this script does not protect.
# DOCS_ONLY_TESTS_DIR overrides the tests folder (the offline test's fixtures only).
# Usage: git diff --no-renames --name-only A B | bash scripts/ci/docs-only.sh      (or: docs-only.sh FILE)
# Exit: 0 docs only; 1 not docs only or nothing to judge.
set -euo pipefail

DOCS='^(docs/|\.claude/.*\.md$|[^/]+\.md$)'
READ_BY_TESTS='^(README\.md$|docs/(GDD\.md$|HOW_TO_PLAY\.md$|art/|balance/|licenses/|plans/2026-10-11-phase-2\.md$|plans/2026-10-19-portrait\.md$|adr/0012-|adr/0014-|adr/0053-))'

tests_dir="${DOCS_ONLY_TESTS_DIR:-$(cd "$(dirname "$0")/../.." && pwd -P)/tests}"
if ! [ -d "$tests_dir" ]; then
  echo "docs-only: cannot read $tests_dir, so nothing counts as documentation"
  exit 1
fi
# Paths that tests open, without res:// and a trailing slash. `|| true`: none found is not an error.
mapfile -t opened < <(
  { grep -rhoE 'res://(docs/[A-Za-z0-9_./+-]+|README\.md)' "$tests_dir" || true; } |
    sed 's|^res://||; s|/*$||' | sort -u
)

# Is $1 a file that a test opens, or below a folder that a test reads?
read_by_tests() {
  local path="$1" p
  [[ "$path" =~ $READ_BY_TESTS ]] && return 0
  for p in "${opened[@]}"; do
    if [ "$path" = "$p" ] || [[ "$path" == "$p"/* ]]; then return 0; fi
  done
  return 1
}

seen=0
if [ "$#" -ge 1 ]; then exec <"$1"; fi
while IFS= read -r path || [ -n "$path" ]; do
  [ -n "$path" ] || continue
  seen=1
  if ! [[ "$path" =~ $DOCS ]] || read_by_tests "$path"; then
    echo "docs-only: $path is not documentation"
    exit 1
  fi
done
[ "$seen" -eq 1 ] || { echo "docs-only: no changed paths"; exit 1; }
echo "docs-only: yes"
