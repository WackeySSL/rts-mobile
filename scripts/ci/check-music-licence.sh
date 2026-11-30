#!/usr/bin/env bash
# The music release gate (ADR 0058 section 8 check 6, plan row R1). ElevenLabs Music made on the
# Creator plan is cleared for development only ("creator-dev"). Before any public or commercial
# distribution of a build or a video with that music (Play testing beyond the team, production, a
# web build shared beyond the team, the store promo), one of these must be true and recorded per
# file in tools/elevenmusic/manifest.json as `music_licence`:
#   company-use            the account is on a plan whose Music Terms cover company use (Scale)
#   written-confirmation   ElevenLabs confirmed in writing that the plan covers it
# Every release workflow runs this before it exports (tests/project/test_music_release_gate.gd);
# the CI check builds and the internal track for the team do not.
# Usage: bash scripts/ci/check-music-licence.sh [--manifest PATH]
# Exit:  0 every file is cleared, 1 a file is still creator-dev (each is named), 2 the manifest is
#        missing, unreadable, empty or names a licence that is not one of the three
set -euo pipefail
cd "$(dirname "${BASH_SOURCE[0]}")/../.."

manifest="tools/elevenmusic/manifest.json"
while [ $# -gt 0 ]; do
  case "$1" in
    --manifest)
      [ $# -ge 2 ] || { echo "check-music-licence: --manifest needs a path" >&2; exit 2; }
      manifest="$2"
      shift 2
      ;;
    *)
      echo "usage: bash scripts/ci/check-music-licence.sh [--manifest PATH]" >&2
      exit 2
      ;;
  esac
done
[ -f "$manifest" ] || { echo "check-music-licence: no manifest at $manifest" >&2; exit 2; }

python3 -I - "$manifest" <<'PY'
import json
import sys

CLEARED = ("company-use", "written-confirmation")
BLOCKED = "creator-dev"
path = sys.argv[1]
try:
    with open(path, encoding="utf-8") as handle:
        files = json.load(handle)["files"]
except (OSError, ValueError, KeyError, TypeError) as error:
    print(f"check-music-licence: cannot read the files of {path}: {error}", file=sys.stderr)
    sys.exit(2)
if not isinstance(files, list) or not files:
    print(f"check-music-licence: {path} lists no files", file=sys.stderr)
    sys.exit(2)
blocked = []
for entry in files:
    name = entry.get("file", "?") if isinstance(entry, dict) else "?"
    licence = entry.get("music_licence") if isinstance(entry, dict) else None
    if licence == BLOCKED:
        blocked.append(name)
    elif licence not in CLEARED:
        print(f"check-music-licence: {name}: music_licence {licence!r} is not one of "
              f"{BLOCKED}, {', '.join(CLEARED)}", file=sys.stderr)
        sys.exit(2)
if blocked:
    for name in blocked:
        print(f"check-music-licence: BLOCKED {name} is {BLOCKED} (development use only)", file=sys.stderr)
    print(f"check-music-licence: {len(blocked)} of {len(files)} music files are not cleared for "
          "release (ADR 0058 section 8 check 6)", file=sys.stderr)
    sys.exit(1)
print(f"check-music-licence: all {len(files)} music files are cleared for release")
PY
