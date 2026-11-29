# P656c2a proof shots (Heron Fords look kit and roads) - for Michael's look check, not for merge

Real game: `scenes/main.tscn` on the Heron Fords skirmish, Compatibility renderer (opengl3) under
xvfb, window 2560 x 1440 = the 1280 x 720 base at scale 2 (device scale factor 2), landscape, fog
hidden. Taken with `scenes/dev/roads_capture.tscn`:

    xvfb-run -a -s "-screen 0 2560x1440x24" godot --rendering-driver opengl3 --path . \
      --resolution 2560x1440 res://scenes/dev/roads_capture.tscn -- --out=<dir> [--svg]

- `heron-roads-zoom-1.png`, `heron-roads-zoom-0.75.png`: the look kit, roads drawn, tanks on and
  beside the road where it crosses the ford.
- `heron-svg-zoom-1.png`, `heron-svg-zoom-0.75.png`: the same frame with today's SVG look (no roads).
- `heron-look-sheet.png`: the two side by side (zoom 1 crop).
- `heron-pieces-sheet.png`: Heron's pieces (bottom) under the standard pieces (top), 2x.
