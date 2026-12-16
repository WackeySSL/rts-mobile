# Row 248 shots: the web loading bar (proof branch, never merged)

Web build of `claude/r248-web-loading`, served by `tools/serve.py` with the wasm and the pack throttled to
3 MB/s (about 28 s for both), captured by `tools/shots.js` in headless Chromium at 412x915 (portrait) and
915x412 (landscape), device scale 2.

- `shots/sheet_portrait.png`, `shots/sheet_landscape.png`: before (top) and after (bottom) at the start of
  the download, at about 40 % of it and when it is done. Before: the empty track on the key art, the engine's
  4 px line at the screen's foot (landscape) and no number. After: the bar fills over the baked track in the
  intro's place and colours, with the percentage above it; the download counts as 0 to 90 %.
- The single shots: `shots/{before,after}-{portrait,landscape}-dl{0,40,90}.png`.

The hand-over to the intro, measured by `tools/order.js` (two runs): download done at 15.2 s; the browser
compiles the engine with the bar at 90 % (about 3 s here); the intro's first frame asks for the hand-over
(18.07 s / 18.18 s); the page's bar goes in the same mutation as the page's overlay (18.11 s / 18.24 s), so
the intro's own bar at 90 % and up is what shows next. In the web preview the test consent form covers the
intro at every start, so its bar is mostly behind the form there.

The "before" shots use the new pack with the old page (only the page differs during the download).
