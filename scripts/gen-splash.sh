#!/usr/bin/env bash
# Regenerate the key-art boot splash (plan row SP2a, ADR 0058 section 2):
# assets/art/splash/boot_splash_keyart.png from the dawn key art, the title, the brand wordmark
# (never edited) and the bar track, with every rect from data/intro_settings.tres. It renders with
# the Compatibility renderer, so it runs under xvfb-run (or on a real display). Then Pillow (the
# prerender bake's Python) quantizes it to 256 colours with Floyd-Steinberg dithering, so the web
# build's loading picture stays near 0.6 MB instead of 1.7 MB.
# Usage: bash scripts/gen-splash.sh [--out PATH]
# Env:   GODOT=<binary> (default: godot).
# Exit:  0 done, 1 Godot printed a script error, 2 a wrong argument, 3 Godot, xvfb-run or
#        python3 with Pillow missing
set -euo pipefail
cd "$(dirname "${BASH_SOURCE[0]}")/.."

GODOT="${GODOT:-godot}"
OUT=""
while [ $# -gt 0 ]; do
  case "$1" in
  --out) [ $# -ge 2 ] || { echo "gen-splash: --out needs a path" >&2; exit 2; }; OUT="$2"; shift 2 ;;
  *) echo "usage: gen-splash.sh [--out PATH]" >&2; exit 2 ;;
  esac
done
for tool in "$GODOT" xvfb-run python3; do
  if ! command -v "$tool" >/dev/null 2>&1; then
    echo "gen-splash: TOOL MISSING: '$tool' is not on PATH (GODOT=/path/to/godot for Godot)." >&2
    exit 3
  fi
done

if ! python3 -I -c 'import PIL' >/dev/null 2>&1; then
  echo "gen-splash: TOOL MISSING: Pillow for python3 (the prerender bake's pin, scripts/prerender.sh)." >&2
  exit 3
fi

bash scripts/seed-extension-list.sh
"$GODOT" --headless --path . --import >/dev/null 2>&1 || true

LOG="$(mktemp -t gen-splash.XXXXXX)"
trap 'rm -f "$LOG"' EXIT
args=()
[ -z "$OUT" ] || args=(-- "--out=$OUT")
status=0
xvfb-run -a "$GODOT" --rendering-driver opengl3 --audio-driver Dummy --resolution 640x640 --path . \
  res://tools/artgen/splash_keyart.tscn "${args[@]}" 2>&1 | tee "$LOG" || status=$?
if grep -q -E 'SCRIPT ERROR|^ERROR:|Parse Error' "$LOG"; then
  echo "gen-splash: Godot reported errors" >&2
  exit 1
fi
[ "$status" -eq 0 ] || exit "$status"
PNG="${OUT:-assets/art/splash/boot_splash_keyart.png}"
python3 -I - "$PNG" <<'PY'
import sys
from PIL import Image
path = sys.argv[1]
image = Image.open(path).convert("RGB")
quantized = image.quantize(256, method=Image.Quantize.MEDIANCUT, dither=Image.Dither.FLOYDSTEINBERG)
quantized.save(path, optimize=True)
print("gen-splash: quantized", path)
PY
