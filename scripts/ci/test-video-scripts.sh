#!/usr/bin/env bash
# Offline test of the video scripts (plan row V2): scripts/capture-video.sh and scripts/make-video.sh
# against stub godot, xvfb-run, ffmpeg and ffprobe that log their arguments and write the file asked
# for. Bad flags are exit 2, a missing tool exit 3, a failing tool exit 1; a good run hands Godot the
# Movie Maker flags, the shape's window size (override.cfg, removed after) and the demo, and ffmpeg
# the loudness target and the H.264 encode. It also pins video.yml: started by hand only, and it
# uploads the MP4s. The real render is row V2's 10-second test render, made in a session.
set -euo pipefail
cd "$(dirname "${BASH_SOURCE[0]}")/../.."

tmp="$(mktemp -d)"
trap 'rm -rf "$tmp"' EXIT
fail() { echo "test-video-scripts: FAIL $*" >&2; exit 1; }

# The stubs. godot records its arguments and the override.cfg it saw, and writes the movie path's
# file; xvfb-run drops its own flags and runs the rest; ffprobe answers a length and, unless the clip
# name has "mute", an audio stream; ffmpeg writes its last argument. MODE=fail makes the tool exit 1.
mkdir -p "$tmp/bin"
cat >"$tmp/bin/godot" <<'EOF'
#!/usr/bin/env bash
printf '%s\n' "$*" >>"$LOG/godot.txt"
cat override.cfg >>"$LOG/override.txt" 2>/dev/null
[ "${MODE:-ok}" != fail ] || { echo "SCRIPT ERROR: stub"; exit 1; }
prev=""
for arg in "$@"; do
  [ "$prev" != --write-movie ] || printf 'avi' >"$arg"
  prev="$arg"
done
EOF
cat >"$tmp/bin/xvfb-run" <<'EOF'
#!/usr/bin/env bash
printf '%s\n' "$*" >>"$LOG/xvfb.txt"
while [ "$#" -gt 0 ]; do
  case "$1" in -a) shift ;; -s) shift 2 ;; *) break ;; esac
done
exec "$@"
EOF
cat >"$tmp/bin/ffprobe" <<'EOF'
#!/usr/bin/env bash
case " $* " in
  *" format=duration "*) echo "2.500000" ;;
  *" -select_streams a "*) case "$*" in *mute*) ;; *) echo 1 ;; esac ;;
esac
EOF
cat >"$tmp/bin/ffmpeg" <<'EOF'
#!/usr/bin/env bash
printf '%s\n' "$*" >>"$LOG/ffmpeg.txt"
[ "${MODE:-ok}" != fail ] || exit 1
for last in "$@"; do :; done
if [ "$last" = - ]; then  # The silence check (volumedetect, -f null -): SILENT=1 reads -inf.
  [ "${SILENT:-0}" = 1 ] && echo "[Parsed_volumedetect_0] max_volume: -inf dB" >&2 ||
    echo "[Parsed_volumedetect_0] max_volume: -3.1 dB" >&2
  exit 0
fi
printf 'mp4' >"$last"
EOF
chmod +x "$tmp/bin/"*
export LOG="$tmp" GODOT="$tmp/bin/godot" XVFB_RUN="$tmp/bin/xvfb-run" FFMPEG="$tmp/bin/ffmpeg"
export FFPROBE="$tmp/bin/ffprobe"

# expect <label> <exit code> <script> <args...>: keeps stdout and stderr in $tmp/out and $tmp/err.
expect() {
  local label="$1" want="$2" script="$3" got=0
  shift 3
  bash "scripts/$script" "$@" >"$tmp/out" 2>"$tmp/err" || got=$?
  [ "$got" -eq "$want" ] || fail "$label: exit $got, want $want ($(cat "$tmp/err"))"
}

# capture-video.sh: flags.
expect "capture: no --out" 2 capture-video.sh
expect "capture: unknown flag" 2 capture-video.sh --out "$tmp/a.avi" --colour red
expect "capture: not .avi" 2 capture-video.sh --out "$tmp/a.mp4"
expect "capture: bad shape" 2 capture-video.sh --out "$tmp/a.avi" --shape round
expect "capture: fps 0" 2 capture-video.sh --out "$tmp/a.avi" --fps 0
expect "capture: fps 121" 2 capture-video.sh --out "$tmp/a.avi" --fps 121
expect "capture: seconds text" 2 capture-video.sh --out "$tmp/a.avi" --seconds ten
expect "capture: missing demo" 2 capture-video.sh --out "$tmp/a.avi" \
  --demo res://tools/capture/demos/none.tres
expect "capture: flag without value" 2 capture-video.sh --out
GODOT="$tmp/bin/no-godot" expect "capture: no godot" 3 capture-video.sh --out "$tmp/a.avi"
grep -q "no-godot' is missing" "$tmp/err" || fail "capture: the missing tool is not named"
FFMPEG="$tmp/bin/no-ffmpeg" expect "capture: square needs ffmpeg" 3 capture-video.sh \
  --out "$tmp/a.avi" --shape square

# capture-video.sh: a run.
expect "capture: tall" 0 capture-video.sh --out "$tmp/clips/t.avi" --shape tall --fps 60 --seconds 10
[ -s "$tmp/clips/t.avi" ] || fail "capture: no clip"
grep -q "wrote $tmp/clips/t.avi (tall, 60 fps)" "$tmp/out" || fail "capture: no wrote line"
line="$(tail -n 1 "$tmp/godot.txt")"
for want in "--rendering-driver opengl3" "--write-movie $tmp/clips/t.avi" "--fixed-fps 60" \
  "--quit-after 600" "res://tools/capture/capture_director.tscn --" \
  "--demo=res://tools/capture/demos/push_short.tres" "--shape=tall"; do
  [[ "$line" == *"$want"* ]] || fail "capture: godot lacks '$want': $line"
done
grep -q "screen 0 1080x1920x24" "$tmp/xvfb.txt" || fail "capture: xvfb screen is not tall"
grep -q "window_width_override=1080" "$tmp/override.txt" || fail "capture: no tall override"
grep -q "window_height_override=1920" "$tmp/override.txt" || fail "capture: no tall override"
[ ! -e override.cfg ] || fail "capture: override.cfg left behind"
expect "capture: square" 0 capture-video.sh --out "$tmp/s.avi" --shape square
line="$(tail -n 1 "$tmp/godot.txt")"
[[ "$line" == *"--shape=wide"* && "$line" != *"--quit-after"* ]] || fail "capture: square: $line"
grep -q "crop=1080:1080" "$tmp/ffmpeg.txt" || fail "capture: square not cropped"
MODE=fail expect "capture: godot fails" 1 capture-video.sh --out "$tmp/f.avi"
grep -q "SCRIPT ERROR" "$tmp/err" || fail "capture: the log is not shown on a failure"
[ ! -e override.cfg ] || fail "capture: override.cfg left behind after a failure"
printf 'keep' >override.cfg
expect "capture: override.cfg exists" 2 capture-video.sh --out "$tmp/a.avi"
[ "$(cat override.cfg)" = keep ] || { rm -f override.cfg; fail "capture: override.cfg overwritten"; }
rm -f override.cfg
# A dangling link is refused too: writing through it and the cleanup would touch the user's link.
ln -s "$tmp/nowhere.cfg" override.cfg
expect "capture: dangling override.cfg link" 2 capture-video.sh --out "$tmp/a.avi"
[ -L override.cfg ] && [ ! -e "$tmp/nowhere.cfg" ] ||
  { rm -f override.cfg; fail "capture: the override.cfg link was followed or removed"; }
rm -f override.cfg

# make-video.sh: flags.
printf 'x' >"$tmp/one.avi"
printf 'x' >"$tmp/mute.mp4"
expect "make: no --out" 2 make-video.sh "$tmp/one.avi"
expect "make: no clip" 2 make-video.sh --out "$tmp/v.mp4"
expect "make: missing clip" 2 make-video.sh --out "$tmp/v.mp4" "$tmp/none.avi"
expect "make: not .mp4" 2 make-video.sh --out "$tmp/v.mov" "$tmp/one.avi"
expect "make: bad shape" 2 make-video.sh --out "$tmp/v.mp4" --shape round "$tmp/one.avi"
expect "make: lufs -5" 2 make-video.sh --out "$tmp/v.mp4" --lufs -5 "$tmp/one.avi"
expect "make: music-db 3" 2 make-video.sh --out "$tmp/v.mp4" --music-db 3 "$tmp/one.avi"
expect "make: missing music" 2 make-video.sh --out "$tmp/v.mp4" --music "$tmp/none.ogg" \
  "$tmp/one.avi"
expect "make: unknown flag" 2 make-video.sh --out "$tmp/v.mp4" --colour red "$tmp/one.avi"
FFPROBE="$tmp/bin/no-ffprobe" expect "make: no ffprobe" 3 make-video.sh --out "$tmp/v.mp4" \
  "$tmp/one.avi"

# make-video.sh: a run of a clip with sound and one without, with the music.
: >"$tmp/ffmpeg.txt"
expect "make: join" 0 make-video.sh --out "$tmp/videos/v.mp4" --shape tall "$tmp/one.avi" \
  "$tmp/mute.mp4"
[ -s "$tmp/videos/v.mp4" ] || fail "make: no video"
grep -q "wrote $tmp/videos/v.mp4 (tall, 2 clips, 5.000 s)" "$tmp/out" || fail "make: no wrote line"
line="$(cat "$tmp/ffmpeg.txt")"
for want in "anullsrc=r=48000:cl=stereo" "[1:v]scale=1080:1920" "[2:a]anull[a1]" \
  "-stream_loop -1 -i assets/audio/music/menu_theme.ogg" "[3:a]aresample" "volume=-8dB" \
  "concat=n=2:v=1:a=1" "loudnorm=I=-14" "afade=t=out:st=3.000" "-c:v libx264" \
  "-pix_fmt yuv420p" "-c:a aac" "-movflags +faststart"; do
  [[ "$line" == *"$want"* ]] || fail "make: ffmpeg lacks '$want': $line"
done
: >"$tmp/ffmpeg.txt"
expect "make: no music" 0 make-video.sh --out "$tmp/v2.mp4" --music none --lufs -16 "$tmp/one.avi"
line="$(cat "$tmp/ffmpeg.txt")"
[[ "$line" == *"loudnorm=I=-16"* && "$line" != *"stream_loop"* ]] || fail "make: no music: $line"
MODE=fail expect "make: ffmpeg fails" 1 make-video.sh --out "$tmp/v3.mp4" "$tmp/one.avi"
# A soundtrack with no sound and no music skips loudnorm (it makes NaN of silence); with sound it
# keeps it; a failed probe stops the run.
: >"$tmp/ffmpeg.txt"
SILENT=1 expect "make: silent, no music" 0 make-video.sh --out "$tmp/v4.mp4" --music none \
  "$tmp/mute.mp4"
line="$(tail -n 1 "$tmp/ffmpeg.txt")"
[[ "$line" == *"[game]anull"* && "$line" != *"loudnorm"* ]] || fail "make: silent: $line"
grep -q "volumedetect" "$tmp/ffmpeg.txt" || fail "make: silent: no silence check"
grep -q "no loudness step" "$tmp/err" || fail "make: silent: not said"
: >"$tmp/ffmpeg.txt"
expect "make: sound, no music" 0 make-video.sh --out "$tmp/v5.mp4" --music none "$tmp/one.avi"
[[ "$(tail -n 1 "$tmp/ffmpeg.txt")" == *"loudnorm=I=-14"* ]] || fail "make: sound: no loudnorm"
printf '#!/usr/bin/env bash\ncase " $* " in *" -select_streams a "*) exit 1 ;; esac\necho 2.5\n' \
  >"$tmp/bin/ffprobe-fails"
chmod +x "$tmp/bin/ffprobe-fails"
FFPROBE="$tmp/bin/ffprobe-fails" expect "make: the audio probe fails" 1 make-video.sh \
  --out "$tmp/v6.mp4" "$tmp/one.avi"


# video.yml: by hand only, the scripts it calls, the artifact.
yml=".github/workflows/video.yml"
[ -f "$yml" ] || fail "no $yml"
on="$(sed -n '/^on:/,/^[a-z]/p' "$yml")"
grep -q "^  workflow_dispatch:" <<<"$on" || fail "video.yml: no workflow_dispatch"
! grep -qE "^  (push|pull_request|pull_request_target|schedule|workflow_run):" <<<"$on" ||
  fail "video.yml: runs on more than workflow_dispatch"
grep -q "^permissions: {}" "$yml" || fail "video.yml: no top-level permissions: {}"
for want in "bash scripts/capture-video.sh" "bash scripts/make-video.sh" \
  "actions/upload-artifact@" "path: build/video/\*.mp4"; do
  grep -q "$want" "$yml" || fail "video.yml lacks '$want'"
done
echo "test-video-scripts: OK"
