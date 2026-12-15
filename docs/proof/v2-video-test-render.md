# V2: the 10-second test render

Plan row V2 (`docs/plans/2026-11-29-intro-and-video.md`) asks for a 10-second test render. It was
made in a cloud session on 2026-12-15, on the branch `claude/v2-video-scripts`. The session ran
xvfb with Mesa's software GL and the Compatibility renderer. The demo was
`tools/capture/demos/push_short.tres`, a row V1 demo script. The video files are not committed.

## Commands

```
bash scripts/capture-video.sh --out <dir>/wide.avi --seconds 10
bash scripts/capture-video.sh --out <dir>/sq.avi --shape square --seconds 2
bash scripts/make-video.sh --out <dir>/test_wide.mp4 <dir>/wide.avi
bash scripts/make-video.sh --out <dir>/test_square.mp4 --shape square \
  --music assets/audio/music/battle.ogg <dir>/sq.avi
```

## Results

| File | Video | Audio | Length | Size | Integrated loudness |
| --- | --- | --- | --- | --- | --- |
| `test_wide.mp4` | H.264, 1920x1080, 30 fps | AAC, menu theme under the game | 10.000 s | 9.0 MB | -13.7 LUFS |
| `test_square.mp4` | H.264, 1080x1080, 30 fps | AAC, `battle.ogg` | 2.000 s | 0.7 MB | -15.1 LUFS |

- **Movie Maker clip.** The 10-second capture is 300 frames at 30 fps. Its video is MJPEG at
  1920x1080 and its audio is PCM. It took about 30 s under xvfb.
- **Loudness.** The 2-second clip is too short for `loudnorm` to reach the -14 LUFS target exactly.
  Clips of promo length should land within about 1 LU of it.
- **Joining clips.** A join of three clips also came out right: a 640x480 test pattern with no
  sound, the square clip, then the pattern again. The output was tall (1080x1920) with `--music
  none`, the clips were padded to the frame, silence filled the clips with no sound, and the result
  was 4.000 s.
- **The frame at 5 s.** It shows the demo's lower third ("THE TREADLINE") over the base at the
  camera's first key.

## Findings

Movie Maker ignores `--resolution` and records at the window size. Without help, every clip came
out 1280x720, the project's base size.

`capture-video.sh` therefore writes an `override.cfg` into the project for the length of the run.
It sets `display/window/size/window_width_override` and `window_height_override` to the shape's
frame. The script removes the file afterwards, even after a failure. It refuses to start where an
`override.cfg` already exists. `/override.cfg` is in `.gitignore`.
