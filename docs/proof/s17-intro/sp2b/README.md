# SP2b boot intro captures (claude/sp2b-intro-player @ 054118bb)

Captured with xvfb and the Compatibility renderer (lavapipe), at half phone size: 540x1200
(portrait) and 1200x540 (landscape), one frame every 100 ms of real time from the first frame.

- `sheet_portrait.png`, `sheet_landscape.png`: the boot splash as the engine shows it (Cover),
  then every captured frame.
- `intro_540x1200.mp4`, `intro_1200x540.mp4`: 0 to 1 s at 10 fps (splash, bar, the open into
  the menu).

Notes:
- Frames 100 to 300 ms show the fake "Test consent form" (editor and web preview only; the capture
  taps Accept at 300 ms). On the phone, UMP's own form shows only when consent is needed.
- The first frame (0 ms) reads back black: it is drawn before the readback; on the phone the
  engine's boot splash stays up until then.
- From 1.2 s the capture shows the first-launch tutorial deploying (a fresh profile), not part
  of SP2b.
- The menu's test banner appears at about 780 ms, before the menu fades in, over the foot of the
  splash (in landscape it covers the wordmark for about 50 ms).
