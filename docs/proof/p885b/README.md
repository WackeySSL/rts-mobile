# P885b proof: climb, arc and ground shadow

Look pending Michael's approval. The left half of every sheet is before (P883, 986026dc4), the
right half after (P885b, the head 7534edc65 of `claude/p885b-arc-wt`). Each sheet is a 2x crop of the
2560x1440 frame (portrait: 1440x2560) around the middle of the screen, where the capture centres
the shot's ground point.

Cases: artillery (the lob), breaker (climb), wildcatter (climb); phases launch (1 tick flown), mid
and late; zoom 1.0 (zoom100) and 0.75 (zoom075). Portrait: artillery at zoom 1.0.
`full-after-artillery-mid-zoom100.png` is one whole frame.

Made with `tools/capture/projectile_capture.tscn`, which this branch extends by a third phase,
`late`, and per-case flight ticks (artillery mid 14 of about 29, late 25; the breaker mid 4, late 8;
the wildcatter 3 and 6). The extension lives only here, so both heads were captured with the same
tool. The camera centres on the ground point, so the lifted shell sits above the middle of the
frame and its shadow on it.

Read: the artillery shell stands about 80 px above its shadow at the top of the lob and comes down
nose-first, the shadow shrinking and fading at the top; the missile rises over its first quarter
second, tilts a little and keeps its exhaust on the tail; the shadow is a soft dark ellipse.

The late phase is not the impact frame (artillery 25 of about 29 ticks; the missiles 8 and 6): the body is
still some px above its shadow there, and the layer never draws the impact tick itself. The tests pin
the landing: at t = 1 the body is on its shadow to the pixel.
