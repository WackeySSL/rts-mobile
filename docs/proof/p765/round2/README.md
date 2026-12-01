# P765 round 2: smoke only; the fireball comes in P773

Code: branch `claude/p765-combat-smoke` at 6e82e3736. In-game captures as in round 1: the real main
scene, synthetic events, splash dormant in the data. The sheets show 333, 1200 and 2200 ms.

What changed since round 1:

- The smoke fills the damage circle. A flipbook quad is drawn at target / fill, where fill is the
  strips' measured late-frame width: explosion smoke 0.734 of its cell, dust 0.591. A blast's late
  smoke is as wide as its damage circle, and a vehicle death's is 80 px. The base stays on the
  ground point.
- The shell-hit dust is twice the size and stands on the ground point.
- The smoke holds its strength longer. A burst holds 1200 ms, then fades to 2600 ms. Dust holds
  800 ms, then fades to 1600 ms.
- The flash has no outline: only the stroke was removed from our `effects_atlas.svg`, with the same
  size and region. See `flash_before_after_8x.png` (left: before, right: after).

Per scene:

- (a) Splash r1500: the late frames are as wide as the circle. At 1200 ms the smoke is about 75 %
  of the width and still dark. At 333 ms it is about 55 % of the width, because the early flipbook
  frames are small.
- (b) Splash and mine r1000: the same rule. Both are dark at 1200 ms and gone by 2600 ms.
- (c) Deep Bore rupture: a cloud 272 px wide over the crater. It is solid at 1200 ms and a thin
  haze at 2200 ms.
- (d) Vehicle death: 80 px of smoke, solid at 1200 ms, a faint wisp at 2200 ms.
- (e) Shell hit: the dust is twice the size and stands on the ground. It reads at 333 and 1200 ms
  and is gone by 2200 ms.
