# P645b proof: Facet 3x3 part 2, beside the Ironward counterparts

## `airfield/`: `renew_airfield` beside `fossil_airfield`
- `sheet_land.png`, `sheet_port.png`: Ironward airfield (Signal) left, Facet airfield (Kobolt)
  right, both whole; grass top row, sand bottom; zoom 0.75, 1.0, 1.5 left to right. The orange
  marker is the low-power marker (no power plant in the capture scene). The two stand two tiles
  apart so the Facet floodlight head does not overlap the Ironward tower in the capture.
- `full/`: the twelve captures; `v_hull.png`: the final hull bake at 2x in the key colour;
  `cmp.png`: the two final hull frames side by side at 2x (Ironward committed, Facet published).
- **For Michael:** the slim floodlight mast with a hexagonal graphite head on the left corner is
  added in the detail data only (not in the `ArtModel`, so not in the SVG). Without it the two
  airfields' silhouettes are too alike (pair 0.854 against the 0.85 bound); with it, 0.825.

Branch for review only; never merged.

## `space/`: `renew_space` beside `fossil_space`
- `sheet_land.png`, `sheet_port.png`, `full/`: the same layout (Ironward left, Facet right).
- `v_hull.png`: the final hull bake at 2x; `cmp.png`: the two hull frames side by side (the lift is
  an `anim` element, drawn apart: not in the hull frames).
- `anim_strip.png`: the lift's 12 frames (`renew_space_anim_f0-f11`), one PNG each.
- **For Michael:** the graphite brackets across the three blue tower bands are detail data; they
  also keep the damaged stage's team share (KRITISK) at 48.4 % under its 50 % bound.

## `strike/`: `renew_strike` beside `fossil_strike`
- `sheet_land.png`, `sheet_port.png`, `full/`: the same layout (Ironward left, Facet right).
- `v_hull.png`: the final hull bake at 2x; `cmp.png`: the two final hull frames side by side.
- `anim_strip.png`: the spark's 4 frames (`renew_strike_anim_f0-f3`).
- **For Michael:** the graphite straps across the column team rings (detail data, as on the space
  centre), and the frame's square cast shadow on the ground.
