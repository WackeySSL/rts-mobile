# B21 proof, round 1: the ramps' back wall

Before/after captures of the Highland showcase (`scenes/dev/highland_showcase.tscn`, fog and HUD off).
- Before: claude/p691-showcase-map @ b86df26fb.
- After: claude/b21-ramp-cheek @ 21502bc24.

Each image puts BEFORE first: on top for landscape, on the left for portrait. They cover:
- 2400x1080 and 1080x2400;
- zoom 1.0 and 2.0;
- these spots:
  - `raised-corner`: the two 4-wide ramps cut into the raised corner;
  - `corner-ramp`: the central corner ramp n, both arm ends;
  - `wide-ramp`: the 8-wide ramps;
  - `lake-cliff`: unchanged, as a control.

What changed: where a ramp is recessed into the plateau, the plateau's camera-facing rock wall now runs from the top down to the ramp's low end. Before, plateau grass showed in an open triangle there.
