#!/usr/bin/env bash
# Records one demo as a clip (plan row V2, ADR 0058 section 6): the capture director
# (tools/capture/capture_director.tscn, row C1) plays a demo script (row V1) under Godot's Movie
# Maker at a fixed frame rate, on xvfb with the Compatibility renderer, so a tick is a fixed number
# of frames and never the clock. The clip is Movie Maker's AVI (MJPEG video, PCM audio: the game's
# own sound); scripts/make-video.sh joins clips, adds music and encodes. Tools only: nothing here
# ships, and video.yml (manual) is the only workflow that calls it.
# Movie Maker records at the window size and ignores --resolution, so the script writes an
# override.cfg with the shape's window size into the project for the run and removes it after
# (it refuses to start where one already exists).
# Usage: bash scripts/capture-video.sh --out PATH [--demo RES] [--shape SHAPE] [--fps N]
#          [--seconds N]
#   --out PATH      the clip to write, a .avi (parent directories are created). Relative paths are
#                   relative to the repository root.
#   --demo RES      the demo script (default res://tools/capture/demos/push_short.tres)
#   --shape SHAPE   wide (1920x1080, default), tall (1080x1920) or square (1080x1080: the middle of
#                   a wide recording, cropped with ffmpeg)
#   --fps N         frames per second, 1 to 120 (default 30)
#   --seconds N     stop after N seconds of film (N * fps frames); default: the demo's end_tick
#   Numbers have at most 4 digits and no leading zero.
# Env:   GODOT=<binary> (default: godot), XVFB_RUN=<binary> (default: xvfb-run),
#        FFMPEG=<binary> (default: ffmpeg; only for --shape square)
# Output: "capture-video: wrote PATH (shape, fps fps)" on success. Godot's own output goes to a log
#        that is shown only when the run fails.
# Exit:  0 the clip was written
#        1 Godot or ffmpeg failed, Godot wrote SCRIPT ERROR or Parse Error, or no clip came out
#        2 bad or unknown flag, a value that is not valid, or an override.cfg already in the project
#        3 Godot, xvfb-run or ffmpeg is missing (a missing tool: nothing is mocked)
set -euo pipefail
cd "$(dirname "${BASH_SOURCE[0]}")/.."
ROOT="$(pwd -P)"

GODOT="${GODOT:-godot}"
XVFB_RUN="${XVFB_RUN:-xvfb-run}"
FFMPEG="${FFMPEG:-ffmpeg}"
SCENE="res://tools/capture/capture_director.tscn"
PATTERN='SCRIPT ERROR|Parse Error'

usage() {
  echo "usage: bash scripts/capture-video.sh --out PATH [--demo RES] [--shape wide|tall|square]" \
    "[--fps N] [--seconds N]" >&2
  exit 2
}
bad() {
  echo "capture-video: $*" >&2
  exit 2
}
number() { [[ "$2" =~ ^[1-9][0-9]{0,3}$ ]] || bad "$1 needs a positive whole number, got '$2'"; }

out=""
demo="res://tools/capture/demos/push_short.tres"
shape="wide"
fps="30"
seconds=""
while [ "$#" -gt 0 ]; do
  case "$1" in
    --out | --demo | --shape | --fps | --seconds)
      [ "$#" -ge 2 ] || bad "$1 needs a value"
      case "$1" in
        --out) out="$2" ;;
        --demo) demo="$2" ;;
        --shape) shape="$2" ;;
        --fps) fps="$2" ;;
        --seconds) seconds="$2" ;;
      esac
      shift 2
      ;;
    -h | --help) usage ;;
    *) bad "unknown flag '$1'" ;;
  esac
done
[ -n "$out" ] || usage
[[ "$out" == *.avi ]] || bad "--out must end in .avi, got '$out'"
[[ "$demo" == res://*.tres ]] || bad "--demo must be a res://...tres path, got '$demo'"
[ -f "${demo#res://}" ] || bad "no demo script at $demo"
number --fps "$fps"
[ "$fps" -le 120 ] || bad "--fps must be 1 to 120, got $fps"
[ -z "$seconds" ] || number --seconds "$seconds"
case "$shape" in
  wide | square) size="1920x1080" play="wide" ;;
  tall) size="1080x1920" play="tall" ;;
  *) bad "--shape must be wide, tall or square, got '$shape'" ;;
esac
[ ! -e override.cfg ] && [ ! -L override.cfg ] ||
  bad "override.cfg already exists in the project (a file or a link); move it away first"

tools=("$GODOT" "$XVFB_RUN")
[ "$shape" != square ] || tools+=("$FFMPEG")
for tool in "${tools[@]}"; do
  if ! command -v "$tool" >/dev/null 2>&1; then
    echo "capture-video: '$tool' is missing (xvfb-run comes with the xvfb package; set GODOT=," \
      "XVFB_RUN= or FFMPEG= to another binary)" >&2
    exit 3
  fi
done

[[ "$out" == /* ]] || out="$ROOT/$out"
mkdir -p "$(dirname "$out")"
work="$(mktemp -d)"
cleanup() {
  rm -f "$ROOT/override.cfg"
  rm -rf "$work"
}
trap cleanup EXIT
printf '[display]\n\nwindow/size/window_width_override=%s\nwindow/size/window_height_override=%s\n' \
  "${size%x*}" "${size#*x}" >override.cfg

raw="$out"
[ "$shape" != square ] || raw="$work/wide.avi"
rm -f "$raw"
limit=()
[ -z "$seconds" ] || limit=(--quit-after "$((seconds * fps))")
status=0
"$XVFB_RUN" -a -s "-screen 0 ${size}x24" "$GODOT" --rendering-driver opengl3 --path . \
  --write-movie "$raw" --fixed-fps "$fps" ${limit[@]+"${limit[@]}"} "$SCENE" -- \
  "--demo=$demo" "--shape=$play" >"$work/godot.log" 2>&1 || status=$?
if [ "$status" -ne 0 ] || grep -qE "$PATTERN" "$work/godot.log" || [ ! -s "$raw" ]; then
  cat "$work/godot.log" >&2
  echo "capture-video: FAILED, Godot exit $status, clip $( [ -s "$raw" ] && echo written || echo missing)" >&2
  exit 1
fi

if [ "$shape" = square ]; then
  if ! "$FFMPEG" -nostdin -v error -y -i "$raw" -vf "crop=1080:1080" -c:v mjpeg -q:v 2 \
    -c:a copy "$out" 2>"$work/ffmpeg.log"; then
    cat "$work/ffmpeg.log" >&2
    echo "capture-video: FAILED, ffmpeg could not crop the square" >&2
    exit 1
  fi
fi
echo "capture-video: wrote $out ($shape, $fps fps)"
