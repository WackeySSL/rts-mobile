# Where the fire sits: today's damage points and the broken parts

`damage_points_today.png`: four building types at SKADET (left) and KRITISK (right), effects off,
every sheet emitter drawn as a cross:
- damage: red;
- dmg_gas: cyan;
- dmg_spark: yellow;
- smoke: white.

`power_plant_broken_points.png`: the spike's new burning points (green circles).

## Findings

- **Where the points come from.** They are the artgen model's `emitters` lines (`assets/art/models/<faction>/<id>.tres`, `"damage x y z [group]"`), projected by artgen into the sheet's `emitter_points`. There is **one set for every stage**, written by hand where a chimney or roof is. For example, the power plant's two `damage` points are its two stacks: `damage -0.72 -0.78 1.2` and `damage -0.3 -0.78 0.8`.
- **They do not sit on the drawn damage:**
  - Power plant: the KRITISK picture's broken part is the collapsed hall roof and a smashed corner. Both flames sit on the stacks.
  - Headquarters: one point sits in the roof hole (good). The smashed corner on the right has none.
  - Renew power: one point sits in the broken crown (good). The others are on the turbine masts.
  - Renew refinery: the points are on the tanks, not on the crushed roof.
- **SKADET has no broken part to burn from.** A building at SKADET shows its intact picture (ADR 0034: no `dmg1` patch), although the models already hold `damage=1` geometry (for example the power plant's `p1` and `p1r` broken walls). So "fire from the broken parts" at SKADET needs either a `dmg1` picture or a flame where the break will open. The spike does the latter.

## The spike's fix (scene 1 only)

`game/view/FxPoints.gd`, a table per building type and stage, in world px from the footprint centre. Points are read off the `dmg2` picture.
- Power plant at KRITISK: three small flames along the break: the collapsed hall roof (0, -22), the smashed left corner (-23, -10) and the dark gap on the right (25, -22).
- Power plant at SKADET: one flame on the hall roof (0, -22), where the break opens later.
- Smoke rises from each flame's tip. Glow and soot go on the host.
- The sizes are today's.

## The lasting fix (outline for a plan row)

1. **Stage-tagged burn points in the model.** New emitter kinds `burn1` and `burn2` in `ArtModel.EMITTER_KINDS`: `"burn2 x y z group=k2"`, one per broken spot, 1 to 4 per stage. They sit on the damaged geometry, at the height of the break. `ArtModel.problems()` requires the group to be a `damage=N` group of the same stage, so a point cannot float off its break.
2. **A default derived from the geometry.** For each `broken` primitive of stage N, a candidate point is its centre in x and y, at the height of its jagged top's low edge (`low=` of its height). That is where the wall is torn. An author keeps, moves or drops these with explicit `burnN` lines. Models with no `broken` primitive get no default and must have lines; `ArtDamage`'s check reports them.
3. **The sheet.** The generator writes `burn1` and `burn2` into `emitters` and `emitter_points`, as it writes `damage` today. The sheet format is unchanged; only the kind names are new. For P644's baked buildings (Ironward 3x3 and on), `BakeBuilding` keeps the `ArtModel` as the source of the silhouette and of the damage pose, and `BakeRig` shares `IsoProjection`'s projection. So the same projected px land exactly on the broken parts of the baked picture, with no manifest change.
   - If a bake-only detail part makes damage (a `_detail.tres` part in a `kritisk_char` group), a `burn` flag on `DetailPart` can add a point the same way.
4. **The game.** `DamageFx.build` reads `burnN` per stage. At stage N it burns those points, with no `LifeClock.pick` of one point at SKADET. It falls back to the `damage` points when a sheet has none, so nothing changes until a model has them. `dmg_gas` and `dmg_spark` stay as they are.
5. **Vehicles.** The same idea: a `burn2` on the hull's damaged part, turned with the hull frame as `damage` is today.
6. **SKADET picture: Michael decides.**
   - (a) Keep the intact picture and put the SKADET flame where the break will open (the spike).
   - (b) Show a small `dmg1` patch, partly undoing ADR 0034, so a SKADET flame has a visible break to come out of.
7. **Tests.**
   - Every shipped building has a `burn2` (and a `burn1` under (b)) within its `dmg2` picture's opaque pixels, and not above the top of its silhouette.
   - The anchoring test of P764 runs on the `burnN` points.

The row fits the artgen lane (art-director: the models' data, `ArtModel`, `ArtDamage`, the regenerated sheets) plus about 60 lines in `DamageFx` (touch-ux-dev or P764). It should land before P764, so that the flipbook anchoring is checked against the right points.
