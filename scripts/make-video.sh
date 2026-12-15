#!/usr/bin/env bash
# Joins clips into one video (plan row V2, ADR 0058 section 6): the clips of
# scripts/capture-video.sh (or any clips ffmpeg reads) in the order given, each scaled and padded to
# the shape's frame at one frame rate, their own sound kept (silence for a clip with none), a music
# track looped under them and faded out at the end, the mix normalised to a loudness target (EBU
# R128), then encoded as H.264 and AAC in an MP4 for the stores and YouTube. Tools only; video.yml
# (manual) is the only workflow that calls it.
# Usage: bash scripts/make-video.sh --out PATH [--shape SHAPE] [--fps N] [--music PATH|none]
#          [--music-db N] [--lufs N] CLIP...
#   --out PATH      the video to write, a .mp4 (parent directories are created)
#   --shape SHAPE   wide (1920x1080, default), tall (1080x1920) or square (1080x1080)
#   --fps N         the frame rate of the video, 1 to 120 (default 30)
#   --music PATH    the music under the clips (default assets/audio/music/menu_theme.ogg, the menu
#                   theme; a match track from assets/audio/music/match/ works too), or none
#   --music-db N    the music's gain in dB before the mix, -40 to 0 (default -8: under the game)
#   --lufs N        the integrated loudness target, -30 to -10 (default -14, as YouTube plays it)
#   CLIP...         one or more clips, in order
# Env:   FFMPEG=<binary> (default: ffmpeg), FFPROBE=<binary> (default: ffprobe)
# Output: "make-video: wrote PATH (shape, N clips, S s)" on success.
# Exit:  0 the video was written
#        1 ffmpeg or ffprobe failed, or no video came out
#        2 bad or unknown flag, a value that is not valid, a missing clip or music file
#        3 ffmpeg or ffprobe is missing (a missing tool: nothing is mocked)
set -euo pipefail
cd "$(dirname "${BASH_SOURCE[0]}")/.."

FFMPEG="${FFMPEG:-ffmpeg}"
FFPROBE="${FFPROBE:-ffprobe}"

usage() {
  echo "usage: bash scripts/make-video.sh --out PATH [--shape wide|tall|square] [--fps N]" \
    "[--music PATH|none] [--music-db N] [--lufs N] CLIP..." >&2
  exit 2
}
bad() {
  echo "make-video: $*" >&2
  exit 2
}

out=""
shape="wide"
fps="30"
music="assets/audio/music/menu_theme.ogg"
music_db="-8"
lufs="-14"
clips=()
while [ "$#" -gt 0 ]; do
  case "$1" in
    --out | --shape | --fps | --music | --music-db | --lufs)
      [ "$#" -ge 2 ] || bad "$1 needs a value"
      case "$1" in
        --out) out="$2" ;;
        --shape) shape="$2" ;;
        --fps) fps="$2" ;;
        --music) music="$2" ;;
        --music-db) music_db="$2" ;;
        --lufs) lufs="$2" ;;
      esac
      shift 2
      ;;
    -h | --help) usage ;;
    --*) bad "unknown flag '$1'" ;;
    *)
      clips+=("$1")
      shift
      ;;
  esac
done
[ -n "$out" ] || usage
[ "${#clips[@]}" -gt 0 ] || bad "no clip given"
[[ "$out" == *.mp4 ]] || bad "--out must end in .mp4, got '$out'"
case "$shape" in
  wide) w=1920 h=1080 ;;
  tall) w=1080 h=1920 ;;
  square) w=1080 h=1080 ;;
  *) bad "--shape must be wide, tall or square, got '$shape'" ;;
esac
[[ "$fps" =~ ^[1-9][0-9]{0,2}$ ]] && [ "$fps" -le 120 ] || bad "--fps must be 1 to 120, got '$fps'"
[[ "$music_db" =~ ^(0|-[1-9][0-9]?)$ ]] && [ "$music_db" -ge -40 ] ||
  bad "--music-db must be a whole number from -40 to 0, got '$music_db'"
[[ "$lufs" =~ ^-[1-9][0-9]$ ]] && [ "$lufs" -ge -30 ] && [ "$lufs" -le -10 ] ||
  bad "--lufs must be a whole number from -30 to -10, got '$lufs'"
for clip in "${clips[@]}"; do
  [ -f "$clip" ] || bad "no clip at $clip"
done
[ "$music" = none ] || [ -f "$music" ] || bad "no music at $music (or pass --music none)"

for tool in "$FFMPEG" "$FFPROBE"; do
  if ! command -v "$tool" >/dev/null 2>&1; then
    echo "make-video: '$tool' is missing (both come with the ffmpeg package; set FFMPEG= or" \
      "FFPROBE= to another binary)" >&2
    exit 3
  fi
done

log="$(mktemp)"
trap 'rm -f "$log" "$log.peak"' EXIT
probe() { "$FFPROBE" -v error "$@" 2>>"$log" || { cat "$log" >&2; echo "make-video: FAILED, ffprobe" >&2; exit 1; }; }

# Whether the joined game sound of `filter` (its [game] pad) is silent: its peak is -inf or below
# -90 dB (volumedetect over a pass that writes nothing). The inputs are the global `inputs`.
silent_mix() {
  local peak
  "$FFMPEG" -nostdin -hide_banner -y ${inputs[@]+"${inputs[@]}"} \
    -filter_complex "${1}[v]nullsink;[game]volumedetect[a]" -map "[a]" -f null - \
    >/dev/null 2>"$log.peak" || { cat "$log.peak" >&2; echo "make-video: FAILED, the silence check" >&2; exit 1; }
  peak="$(sed -n 's/.*max_volume: \(-\{0,1\}[0-9.inf]*\) dB.*/\1/p' "$log.peak" | tail -n 1)"
  rm -f "$log.peak"
  [ -n "$peak" ] || { echo "make-video: FAILED, the silence check read no peak" >&2; exit 1; }
  [ "$peak" = "-inf" ] || awk -v p="$peak" 'BEGIN { exit !(p < -90) }'
}

# The clips are inputs 0..n-1; a silent input for each clip with no sound follows them, then the
# music.
inputs=()
silent_inputs=()
filter=""
joined=""
total="0"
n="${#clips[@]}"
for i in "${!clips[@]}"; do
  clip="${clips[$i]}"
  length="$(probe -show_entries format=duration -of default=nw=1:nk=1 "$clip")"
  [[ "$length" =~ ^[0-9]+(\.[0-9]+)?$ ]] || { echo "make-video: FAILED, no length for $clip" >&2; exit 1; }
  total="$(awk -v a="$total" -v b="$length" 'BEGIN { printf "%.3f", a + b }')"
  inputs+=(-i "$clip")
  filter+="[$i:v]scale=${w}:${h}:force_original_aspect_ratio=decrease,pad=${w}:${h}:(ow-iw)/2:(oh-ih)/2,"
  filter+="setsar=1,fps=${fps},format=yuv420p[v$i];"
  has_audio="$(probe -select_streams a -show_entries stream=index -of csv=p=0 "$clip")"
  if [ -n "$has_audio" ]; then
    filter+="[$i:a]aresample=48000,aformat=channel_layouts=stereo[a$i];"
  else
    filter+="[$((n + ${#silent_inputs[@]} / 6)):a]anull[a$i];"
    silent_inputs+=(-f lavfi -t "$length" -i "anullsrc=r=48000:cl=stereo")
  fi
  joined+="[v$i][a$i]"
done
silent=$((${#silent_inputs[@]} / 6))
inputs+=(${silent_inputs[@]+"${silent_inputs[@]}"})
filter+="${joined}concat=n=${n}:v=1:a=1[v][game];"
fade="$(awk -v t="$total" 'BEGIN { s = t - 2; if (s < 0) s = 0; printf "%.3f", s }')"
if [ "$music" = none ]; then
  # loudnorm turns pure silence into NaN, which the AAC encoder refuses: a soundtrack with no
  # sound at all (clips with no audio, or a quiet capture) keeps its silence instead.
  if silent_mix "$filter"; then
    echo "make-video: the game sound is silent and there is no music: no loudness step" >&2
    filter+="[game]anull,aresample=48000[a]"
  else
    filter+="[game]loudnorm=I=${lufs}:TP=-1.5:LRA=11,aresample=48000[a]"
  fi
else
  inputs+=(-stream_loop -1 -i "$music")
  filter+="[$((n + silent)):a]aresample=48000,aformat=channel_layouts=stereo,volume=${music_db}dB,"
  filter+="atrim=0:${total},afade=t=out:st=${fade}:d=2[music];"
  filter+="[game][music]amix=inputs=2:duration=first:normalize=0,"
  filter+="loudnorm=I=${lufs}:TP=-1.5:LRA=11,aresample=48000[a]"
fi

mkdir -p "$(dirname "$out")"
if ! "$FFMPEG" -nostdin -v error -y ${inputs[@]+"${inputs[@]}"} -filter_complex "$filter" -map "[v]" -map "[a]" \
  -c:v libx264 -preset slow -crf 20 -profile:v high -pix_fmt yuv420p -r "$fps" \
  -c:a aac -b:a 192k -movflags +faststart -t "$total" "$out" 2>>"$log" || [ ! -s "$out" ]; then
  cat "$log" >&2
  echo "make-video: FAILED, ffmpeg could not encode $out" >&2
  exit 1
fi
echo "make-video: wrote $out ($shape, $n clips, $total s)"
