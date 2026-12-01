# P771 look page: flames, glow, jet and stack flare on the FX shader

Gate: Michael. The look waits for his approval.

Before is head 434ef7c3c (P764). After is head 7f0e7d97e (P771). Map: Kestrel Flats, own side, match
paused 90 ticks after the hp is set.

## Start here
- `sheets/closeups-before-after.png`: 2x close-ups, before on the left and after on the right.
  It shows a KRITISK building, KRITISK tanks, the gas jet and the refinery stack flare.
- `sheets/sheet-<orientation>-<scene>.png`: one sheet per scene. The top row is zoom 1.0 and the
  bottom row is zoom 2.0; before is on the left, after on the right.
  - Orientations: landscape 1280x720 and portrait 720x1280.
  - Scenes: burning-base, kritisk-tank, gas-jet, stack-flare, collapse (2 ticks after the barracks
    died).
- Full-size frames: `before/` and `after/`. Crops: `closeup/`.

## What changed
- Building fire, vehicle fire (KRITISK), collapse fire, the gas jet and the stack flare are drawn
  by the shader.
  - Colour: a blackbody ramp, with yellow-white cores and orange-red edges.
  - Shape: 4 octaves of noise, flickering on match time.
  - Base: it fades out irregularly, so there is no straight edge.
- The glow is a radial warm ramp. It now draws over the smoke, as additive light.
- Effects "reduced" draws the old sprites, as before.
- No fallback texture: the region-local UV comes from a generated cell on the FX page. Draw calls
  stay at 20 / 21 / 27.

## Note on the jet
No shipped building shows a gas jet in play today, because every sheet with `dmg_gas` also has
`burn2`, and DamageFx has had no birth path for the jet since P754. The jet scene adds two jets by
hand next to the weld shed (one blowing right, one mirrored blowing left), before and after alike.
The jet uses the same flame ramp.
