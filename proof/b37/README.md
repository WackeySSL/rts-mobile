# B37 proof: the base HUD hides in a mission without a base

Headless captures of `scenes/main.tscn` (Compatibility renderer, xvfb), still at frame 40.

- `b37_landscape.png` (1830x824 each, half scale) and `b37_portrait.png` (824x1830 each, half scale),
  left to right:
  1. BEFORE, Night Crew (c1m2, units only), on main c8bd9f56: credits 2000, power 0/0 and BUILD show.
  2. AFTER, Night Crew, on claude/b37-nobase-hud: the economy pill is the menu button alone, and BUILD
     is gone. No gap.
  3. AFTER, Cold Start (c1m1, a base mission): unchanged, with credits, power and BUILD.

Proof only; this branch is never merged.
