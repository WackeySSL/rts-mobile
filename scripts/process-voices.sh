#!/usr/bin/env bash
# Turn the raw ElevenLabs responses into the shipped voice lines (ADR 0057 sections 5 and 7).
# No network call. Never run in CI (a local tool like gen-sfx.sh --check).
# Usage: bash scripts/process-voices.sh [--check]
#          no argument   tools/voicegen/raw/<faction>/<line>.pcm -> assets/audio/voice/<faction>/<line>.wav
#                        and tools/voicegen/manifest.json
#          --check       write nothing; name every WAV or manifest that differs from the processed raw files
# Env:   GODOT=<binary> (default: godot).
# Exit:  0 done (--check: nothing differs), 1 an invalid line file, raw file or a Godot script error,
#        2 wrong argument, 3 Godot missing, 4 --check found a difference.
set -euo pipefail
cd "$(dirname "${BASH_SOURCE[0]}")/.."

GODOT="${GODOT:-godot}"
if ! command -v "$GODOT" >/dev/null 2>&1; then
  echo "process-voices: GODOT MISSING: '$GODOT' is not on PATH (set GODOT=/path/to/godot)." >&2
  exit 3
fi
for arg in "$@"; do
  [[ "$arg" == "--check" ]] || { echo "process-voices: usage: process-voices.sh [--check]" >&2; exit 2; }
done

# The project's class cache (autoloads) must exist before a --script run, as in gen-sfx.sh.
bash scripts/seed-extension-list.sh
"$GODOT" --headless --path . --import >/dev/null 2>&1 || true

LOG="$(mktemp -t process-voices.XXXXXX)"
trap 'rm -f "$LOG"' EXIT
status=0
"$GODOT" --headless --path . --script res://tools/voicegen/voicegen.gd -- process "$@" 2>&1 | tee "$LOG" || status=$?
if grep -q -E 'SCRIPT ERROR|^ERROR:|Parse Error' "$LOG"; then
  echo "process-voices: Godot reported errors" >&2
  exit 1
fi
exit "$status"
