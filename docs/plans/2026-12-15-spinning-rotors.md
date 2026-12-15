# Plan: spinning rotors (queue row 209)

Status: built, 2026-12-15. Michael approved row 209 as its own task on 2026-12-15; the lead and
the art-director lens said go with changes the same day (the decisions below). Gate: Michael sees
the rotors move before merge.

## Decisions (lead and art lens, 2026-12-15)

1. Option A, the top-down frame turned by the view: yes.
2. Idle on the pad, never a full stop while it flies: yes. "Land on the pad" is a follow-up row.
3. The tail rotors, the Ferrywing's fan and the pushers of both crews (the Kite Crew too, so the
   crews match) lose their baked blades for a small static translucent blur disc (a flat ellipse,
   the `disc` primitive) in the hull frame, at the main rotor's blur opacity. Never blades and a
   disc together on a 2-6 px prop.
4. The rotor's shadow is a soft static disc in the shadow group (`ArtShadow.OPACITY`'s one 35 %
   group), a bit smaller than the blade circle (`ArtRotor.SHADOW_SCALE` 0.85, at fill-opacity
   0.5 inside the group). No turning shadow sprite.

Changes to the plan, as built:

- a. The `rotor` part has two frames: f0 the blades, f1 the blur disc (15 % of the rotor's tint,
  one flat fill, no gradient, no filter). The disc is its own sprite under the blades, so its
  opacity follows the speed with one `modulate.a` write a frame: 0 at idle, 1 at full speed.
- b. The blades take the material's top tone, a lighter root (the light edge, to 30 % of the
  radius) and a darker tip band (the right-face tone, from 82 %), no directional gradient; at least
  8 px wide at 2x in the plan frame, so still 2 px at zoom 1 after the view's (1, 0.5) squash at
  every angle (review lens 2; 4 px left a blade along screen x 1 px thin). A hub cap (a `prism` of
  the `rotor` part) is drawn over the blade roots in the same frame (the Ferrywing's mint cap).
- c. `LifeSettings`: `rotor_full_rev_s` 2.0, `rotor_idle_rev_s` 0.7, `rotor_spinup_ms` 1200,
  `rotor_spindown_ms` 1400. The strobe limit is half the blade spacing a frame: for the five-blade
  Skyhauler 36 degrees, so 6 rev/s at 60 fps and only 2.5 rev/s at 25 fps. 2.0 rev/s is 12 degrees
  a frame at 60 fps and 28.8 at 25 fps (a 40 ms frame); `test_air_rotors.gd` pins every craft under
  its 25 fps limit (review lens 2: 2.5 rev/s left no margin for a slow frame).
- d. The hull keeps its mast and hub (only the blade rods moved to the `rotor` part). The gallery's
  last row shows the hull alone at 32 px in grey for the silhouette check.
- e. `scenes/dev/art_gallery.tscn` (the Iso page): each rotor craft in both team colours on grass and
  sand, its rotors turning at full speed, and the 32 px grey row.
- f. Once Michael approves, `assets/art/STYLE.md` records the `plan` projection and the `rotor`
  element in the same PR.

Built differently from the draft:

- "Parked" is read from the snapshot, which has no pad points (the sim's derived `pad_xy` and
  `field_rows` are not copied): a flyer that did not move in the tick and stands over the footprint
  of one of its owner's airfields (as `Air` seats an idle aircraft over its airfield) turns at idle.
  Only high-air craft park: a low-air drone squad (Hoist Crew) is never seated, so it stays at full.
- A new rig starts at its target speed, not at 0: a flyer first seen out of the fog, at a load or
  in a replay is already flying (review lens 1). The spin-up rate still eases every later change.
- Parked needs the craft's `home` airfield (0: never parked), built (`build_left` 0), not any
  airfield of its owner (review lens 2). Each rotor after the first turns from its own start angle
  (`LifeClock.pick` with the hub's index), so a Hoist Crew's three do not turn in lockstep.
- The hubs are the centres of the `rotor` part's `disc` primitives (axis z); the sheet gets one
  `rotor` emitter per hub from them, so a model states each hub once.
- No `IsoSheetDef.keyed` change: an SVG frame is keyed by its text, and the rotor frames carry no
  team colour, so `IsoAtlas` packs one slot per faction for them already.

## Problem

Rotors stand still in flight. The blades are `hull` prims of the flyer models, so they are baked
into every hull frame at one angle:

| Craft | Model | Rotors today (all `hull` prims) | Frames |
|---|---|---|---|
| Skyhauler | `fossil/fossil_transport.tres` | five-blade main rotor (rods at z 0.818 round the hub at 0.017, 0); a small tail rotor on the fin | 16 dirs |
| Ferrywing | `renew/renew_transport.tres` | four-blade main rotor with a mint hub; a shrouded tail fan | 16 dirs |
| Hoist Crew | `fossil/fossil_drone.tres` | three autogyros, each a two-blade rotor (z 0.727) and a small pusher propeller | 8 dirs |
| Kite Crew | `renew/renew_drone.tres` | no rotor: three delta-wing trikes, each a small pusher propeller | 8 dirs |

No other unit or aircraft has a rotor (the fighters and bombers are jets).

## Recommendation: one top-down rotor frame, turned by the view

The main rotor is a horizontal disc. Under our projection (dimetric 2:1, ADR 0023) the ground
plane maps as `(x, y) -> (x - y, (x + y) / 2)`: a 45-degree turn and a scale of sqrt 2, then a
vertical squash by 0.5. A sprite of the rotor seen from straight above therefore shows the rotor
exactly at any blade angle, with no stepping, when we:

- set the sprite's `rotation` to the blade angle plus 45 degrees, and its scale to sqrt 2 (folded
  into the bake scale of the frame);
- parent it to a `Node2D` with `scale = (1, 0.5)`.

The blade angle is independent of the hull's heading, so one frame serves all 16 (or 8) directions.

Steps:

1. **Art (tools/artgen):**
   - Move the main-rotor blade prims from `hull` to a new element `rotor` (as `door` is for the
     buildings). The hub, mast and Ferrywing's mint hub stay in `hull`.
   - Render `rotor` once, top-down: a new `plan` projection in `ArtRender`, used only for this
     element.
   - Mark each hub with a new emitter kind `rotor x y z` in the model. The sheet already projects
     emitters per direction (`emitter_points`), so the view gets each hub's screen offset for
     every heading. The Hoist Crew has three: one rotor frame, three hub points.
   - `IsoSheetDef.keyed(&"rotor")` is false: the blades carry no team colour, so there is one
     atlas slot per faction, not one per player.
   - The hull shadow keeps a soft static disc where the blades were. A spinning rotor's shadow
     reads as a blurred disc anyway, and it costs nothing at run time.
2. **View (game/view/AirLayer.gd plus a small `RotorSpin` helper):**
   - A rig gets one squash node and one sprite per hub, pooled with the rig. Each sprite is a
     page-2 region drawn after the hull.
   - Each frame writes one `rotation` per sprite. Nothing is allocated.
3. **Data:**
   - New `rotor_*` exports in `LifeSettings` (`data/life_settings.tres`): full and idle revs a
     second, `rotor_spinup_ms`, `rotor_spindown_ms`.
   - Rule 5: no number lives in code.

### Alternatives weighed

| Option | Atlas cost (page 2; cross page today 3232 of 3584, 352 rows free) | Draw calls | Look |
|---|---|---|---|
| **A. Top-down frame, turned (recommended)** | 3 cells per cross page (Skyhauler, Ferrywing and gyro rotors, ~100, ~95 and ~45 px square); estimate at most +110 rows, likely less, since they fill shelf gaps. To be measured. | +0: same page as the hulls, drawn in the same z 20 batch | smooth at any speed; one texture filter to check (below) |
| B. N baked rotor phases in every hull frame (artgen) | 16 dirs x N phases x 2 players for the transports, plus 8 x N x 2 for the Hoist Crew: N = 3 adds ~160 hull cells of ~178x110, over 1000 rows. Over the budget. | +0 | stepped (N phases) |
| C. A rotor part per direction, N phases, not keyed | 16 x N cells per craft, ~300-400 rows for N = 4 | +0 | stepped; wastes the direction-independence |

A is the only option that fits page 2 comfortably, and it gives the smoothest motion.

- **Units:** +1 sprite per main rotor, so +3 for a Hoist Crew squad. With the arena's 16 aircraft
  (`perf_air.tres`) that is at most ~48 sprites, each costing one property write a frame. The
  150-unit budget isn't at risk.
- **Filtering risk:** a turned region can sample its atlas neighbours. The rotor cells get the same
  padding or `region_filter_clip_enabled` treatment the damage patches use (`IsoAtlas`, the
  P159 notes). The thin blades are drawn 2 px or wider so they don't shimmer when turned.

## Where it lives

View only: `game/view/` and the art tools. The sim, the snapshot columns and the Commands stay
unchanged (rule 1).

- The spin runs on match time (`LifeClock.ms`, as the bob does). It therefore stops when the
  match is paused, and replays and captures are deterministic.
- Each rig gets a start phase from its id (`LifeClock.pick`, a new salt), so rotors don't turn in
  step.

## Ground versus air

The view has no landed pose today: every flyer hovers at its `fly_px` or `low_fly_px`, on its pad
too (`AirLayer`). I keep that, so a rotor never stops entirely in normal play.

| State (all from the snapshot and the rig, view side) | Target speed |
|---|---|
| Airborne (moving, hovering, attacking, carrying) | full, `rotor_full_rev_s` |
| Parked: its own airfield is set (`air_field`), it is within reach of its pad (`pad_xy`) and it didn't move this tick | idle, `rotor_idle_rev_s` (about a third of full) |
| Just made (a new rig) | starts at its target (built: it may come out of the fog already flying) |
| Falling (`air_fall_ms`) | spin-down towards 0 over the fall (it autorotates as it drops) |

- The speed eases between targets linearly over `rotor_spinup_ms` and `rotor_spindown_ms`. The
  angle integrates the eased speed, so the blades never jump.
- A full stop on the pad only looks right if the hull also sets down. I suggest that as its own
  follow-up row ("flyers land on the pad"), which touches the hull lift, the tap and the shadow;
  once it lands, the idle speed there becomes 0 with the same code.
- **Tail rotors, the Ferrywing's fan and the pusher propellers (Kite and Hoist Crews):** these are
  vertical and only 2-6 px at phone zoom. Their disc depends on the heading, so spinning them costs
  frames per direction. I leave them baked in this row. The art lens may ask for a static blur disc
  in place of the blades (it costs nothing). Kite Crew therefore has no change in this row.

## Reduced effects

Rotors still spin with `life.reduced`: it is cheap, and a still rotor reads as broken. Only the bob
stays off, as today. If the art lens adds a blur disc that pulses, `reduced` turns the pulse off.

## Tests

- **`tests/art/` (artgen):**
  - the three rotor craft each have a `rotor` part of 1 frame;
  - one `rotor` hub point per rotor in every direction, near the hub's projection;
  - no blade prim left in `hull`;
  - the allowed materials;
  - `keyed(&"rotor")` is false;
  - the re-run CLI check (`gen_art_cli`) is the same.
- **`tests/view/test_air_rotors.gd` (new):**
  - the angle at a given match time for a given id is pinned;
  - a new rig at its target, spin-up, idle on the pad, full when it moves, spin-down in the fall;
  - `reduced` still spins;
  - pause (frozen match time) stops it;
  - the rotor sprites come from the pool and return with the rig;
  - an allocation scan of a frame shows none;
  - the hub offset follows the hull's frame when it turns.
- **`tests/view/test_air_layer_batch.gd`:** stays "+2 draw calls". The rotor sprites are page-2
  regions in white with no material, drawn in the hulls' batch. The test gains the rotor sprites
  to its count.
- **Pins:**
  - **Atlas:** in `test_iso_atlas_budget.gd`, `TODAY2_CROSS`, `TODAY2_MIRROR_DERRICK` and
    `TODAY2_MIRROR_LUMEN` move. The hull cells may also shrink, since the blades leave the hull.
    The frame count in `test_iso_atlas.gd` gains 3. The page classes and mission sheets pins move
    if page 2 feeds them.
  - **Shadow and sheet:** the rotor craft's hull and shadow SVGs change, and
    `head_boxes`/`gen_art_cli` re-run.
  - **Perf:** `tests/perf/` reads the sim only (the golden hashes and `air_cost_bounds` are World
    state), so no perf pin moves. No timing runs.
- **Look:** shots of each rotor craft hovering, parked and falling, in landscape and portrait,
  plus a short web-preview note or GIF for Michael showing them move.

## Size and order

- **Production code:** about 60 lines in artgen (`plan` projection, `rotor` element, emitter kind)
  and about 120 in the view (`AirLayer` and `RotorSpin`). The rest is data, art and tests. That
  is one PR, under 400 lines.
- **Order:**
  1. the art step, with its pins;
  2. the view step;
  3. the shots.

  All three go in one PR, because the hull loses its blades in the same change that draws them
  spinning. Otherwise main would ship craft without blades.
- **Overlap:** any open row on the flyers' sheets or page 2 (the follow-ups of P266) re-pins after
  whichever merges first, as P803 and P266 did.

## Open points for the lead and the art lens

1. Recommendation A, the top-down frame turned by the view: yes or no?
2. Idle speed on the pad (about a third) with no full stop, and the "land on the pad" follow-up
   row: yes or no?
3. The tail rotors and pusher propellers stay baked, maybe with a static blur disc. Is that
   enough for row 209?
4. A soft disc in the hull shadow, or a turning rotor shadow (+1 sprite on the shadow batch)?
