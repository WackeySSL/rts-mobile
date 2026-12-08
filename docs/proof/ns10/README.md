# NS10 proof: main menu CONTINUE / PLAY / MORE, PLAY and MORE levels

Renders at 2x of the floor phones: 1280x720 = 640x360 dp (`smallest`), 720x1280 = 360x640 dp
(`smallest_portrait`), plus the cutout twins (`*_cut*`) for the main menu. `mockup-*` are the
approved NS5 frames (`claude/ns5-menu-mockups`, 221a366e0) for side-by-side comparison.

- `main-*`: the main menu, two panes sideways, one column upright.
- `main_banner-*`: the same with the start-page banner band; the air above the banner is now
  16 dp (`start_banner_gap_dp` 48 -> 16).
- `play-*`, `more-*`: the new levels.

Round 2 (Michael, 2026-12-08): in two panes the buttons start level with the tagline, the strip beside TREADLINE is free; the profile line is gone and the footer bar shows only for the web FULL SCREEN chip. Rank shows 1 here where the mockups show rank 3.
