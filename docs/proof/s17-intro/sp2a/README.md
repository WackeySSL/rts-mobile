# SP2a look gate: the key-art boot splash (proof only; Michael sees it before SP2b)

- `boot_splash_keyart.png`: the 1280 px PNG exactly as SP2a commits it (branch `claude/sp2a-splash-art`).
  It is made by `scripts/gen-splash.sh` and quantized to 256 colours (0.56 MB).
- `first-frame-<size>.png`: what the phone shows first, at 1280x720, 720x1280, 2400x1080 (20:9
  landscape) and 1080x2400 (20:9 portrait). That is the PNG under the engine's Cover stretch, so the
  boot splash, and IntroPlayer v2's first frame (SP2b) with the same picture and maths. The bar is
  empty.
- `bar60-<size>.png`: the same frame with the bar 60 % filled (orange to cyan), as IntroPlayer v2
  draws it over the track while loading. In SP2b the picture also drifts 2 % sideways and the two
  flares flicker; with Reduced effects it is still.
- `contact-first-frames.png`: the four first frames side by side.

The wordmark is AppCode ApS's `appcode_wordmark_white.svg`, rendered unmodified and only scaled.
