# ADR 0027: Unit life and effects (a view-only animation layer)

Status: accepted, 2026-11-02 (Michael; his answers below). Proposed the same day on `main` at
3c29b16 and revised after the lead's one-lens docs review (contract and feasibility). Plan:
`docs/plans/2026-11-02-unit-life.md` (rows P132-P154; P132 is this ADR and plan, with the dated
notes in ADR 0007 and ADR 0023; the lead's P26aq applies the svg-art-style text and the ROADMAP
line). Amends ADR 0007 §10 (one new event kind), ADR 0023 §2 (the z table, the draw-call forecast,
"damage states and animations are not Phase 3") and §5 (the frame names, "out of Phase 3: building
damage states and animations"). Everything else here is view and art: no rule, state column,
Command or golden hash changes.

Status note (2026-11-03, the docs row after wave y): §3, §8 and the Consequences carry dated
status notes: a standing vehicle never shakes, and a driving one rumbles (Michael's decision of
2026-11-03, P140b); `StrikeFx` draws up to four line calls per net while it settles (P141); the idle
gates stay in `UnitLayer`. No accepted text changed.

Status note (2026-11-03, P26ar docs; ADR 0028 accepted 2026-11-03 on #291): §3, §4 and §8 carry
dated status notes for ADR 0028 (damage states): `AirFx`'s damage quota becomes a ring of 64 for
buildings and vehicles; building stages are parts, not frames, and spend about 268 of the page's
free rows; `reduced` keeps the stages and drops the sparks. P148 is reworked there. No accepted text
changed.

Status note (2026-11-04, P26as; ADR 0029 accepted 2026-11-04): §3 and §8 carry dated status notes
for ADR 0029 (buildings shot to pieces): `AirFx`'s damage ring is 80, beside a collapse ring of 40
and a hit ring of 16; `reduced` keeps the fire and the flashes and drops embers, chips, debris and
the smoke over a crater. No camera shake (Michael's answer 4): the camera still moves only by the
player's hand. No ruin (Michael, 2026-11-04). No accepted text changed.

Status note (2026-11-09, P230/P270b docs; ADRs 0036 and 0037 accepted 2026-11-09): §7: the
`STRIKE` event gains kind 3, `[5, building id, 0, 0, 3, owner, 0, 0]`: no landing tick, because
the satellite's sweep has no end. ADR 0037 adds events 7 (`MINE_BLAST`) and 8 (`REPAIRED`); ADR
0036 adds 6 (`UNLOADED`). No accepted text changed.

Status note (2026-11-13, P200b, the lead; ADR 0035 accepted 2026-11-09): ADR 0035 amends "ADR 0027
§9's" forecast; the figure is in §3's "Draw calls" item, so the dated note is at the end of §3
(18 ordinary, 19 with a strike, about 25 at worst), with a pointer at the end of §9. No accepted
text changed.

Status note (2026-11-24, P621b docs; ADR 0050 accepted 2026-11-24): §4's page rule (3584 rows at
bake scale 1.0) is unchanged by the detail levels, because the canvases keep their size. ADR 0050
§1 adds per-frame budgets (units 600 polygons and 64 KB; a 3x3 building 1,500 polygons and 128
KB). The fourth zoom level (2.0) is baked at today's scale and is soft past 1.5 by choice (ADR
0050 §6). No accepted text changed.

Status note (2026-11-29, P740, architect): an amendment to §4 is **proposed** at the end of this
ADR ("Amendment (2026-11-29, P740)"): the 3584 rule per match class with the relief band in it, and
the band baked lit only. Until it is accepted, §4 and its notes hold as written. No accepted text
changed.

## Michael's answers (2026-11-02)
1. **Now:** the life lanes run beside HUD v2; where the lead must choose, HUD and the Phase 3 gate
   rows go first.
2. **Yes to P148, P149 and P150; P151-P154 later**, when lanes are free (they stay rows).
3. **A:** a `reduced` flag in data now; the player's switch comes with Phase 5's settings screen.
4. **Life freezes with the match** in a pause.
5. **A:** the Deep Bore's bore lance; the Blackout Array's light seed and mint hex net.
6. **A:** the offline glyphs show at once; the net lands about 0.6 s later.
7. Yes to the svg-art-style text (the lead applies it in P26aq).

## Context
- **Michael, 2026-11-02** (in Danish, translated): "When tanks fire, the turret gives a small jerk.
  When soldiers move, they move their legs. When they stand still they could shift a little, so the
  game feels more alive. Include the extra ideas (dust behind driving tanks, smoke from the
  refinery, a radar dish turning on a building) - the more small details the better. Also when a
  superweapon fires, something should come out of the building that launches it, and a graphic
  strike should come down from the air onto the chosen area."
- **Today** a rig is a `Node2D` in `WorldSort` with `Shadow`, `Hull` and `Turret` sprites on the
  match's one atlas (ADR 0023 §2); a region changes only when a 16-step direction changes; a
  building is a `Body` (and a defence's `Head`) that never moves; `EffectsLayer` (z 50) draws
  flashes, tracers, puffs and bursts from `SHOT`, `IMPACT` and `DIED` on the frame clock
  (`Time.get_ticks_msec`). ADR 0023 §2 and §5 put building animations and damage states out of
  Phase 3. Squads have one frame per direction, so they glide.
- **What the view can read.** The snapshot has every column the life needs (positions and
  `prev_pos_*`, `target_row`, `hp` and `type_max_hp`, `harvest_mode`, `build_left`,
  `offline_until`, `power_made`/`power_used`, `strike_x/y/tick`, `type_strike_radius`) and every
  `SHOT`, `IMPACT` and `DIED`, except one thing: **a blackout leaves no point.**
  `Strike.apply_superweapon` writes `strike_x`/`strike_y` only for a rupture; a blackout only sets
  `offline_until` on the buildings it hits, so the view cannot place a falling effect on its area,
  and it learns which building fired only by diffing `ready_tick`. The snapshot has no move class
  (`type_move_class` is not copied, and every vehicle has the same one), so tracks versus wheels is
  an art fact.
- **Budgets.** CLAUDE.md rule 6 (150 units at 60 fps on a mid-range 2021 phone), ADR 0014's
  main-thread `work_p95_ms` 5.6 on the phone card, ADR 0023 §2's draw-call forecast (14, about 19
  in the worst moment, trigger 40) and its one atlas page of at most 4096 x 4096 for the sorted world.
- **Fog and own state** (ADR 0010 §2, ADR 0020 §1, ADR 0023 §2): the fog lies on the ground at z 4;
  objects above it are hidden by their own rules; effects are born only on seen tiles. A player's
  power totals and an own row's `order` and `harvest_mode` are that player's state (`PlayerView`
  hands them out for own rows only).
- **Phase.** We are in Phase 3 (HUD v2 lanes running). Unit life is polish (ROADMAP Phase 5), asked
  for now by the owner. It touches no file of the HUD lanes except `scenes/main.tscn` once.

## Decisions in short
1. Unit life is **view and art only**. The sim gains one event kind, `STRIKE` (§7), and nothing
   else. No view state feeds back; life never moves a rig's or building's node, so sort keys, picks,
   bars and orders are unchanged.
2. **The life clock** is match time, `(tick + alpha) x 1000 / 15` ms from the published snapshot
   and `runner.alpha()`; variation comes from an integer hash of the entity id. No `Time`, `randi`,
   `randf`, `RandomNumberGenerator`, `hash()` or Particles node in life code (§2).
3. **Where life draws:** on the existing sprites (region, offset and position writes on change only;
   one `Anim` child per animated building, made with the building), and in three pooled layers under
   one `LifeFx` node: `GroundFx` z 3, `AirFx` z 25, `StrikeFx` z 55, each ring split into fixed
   quotas per kind (§3).
4. **Art gets a frame axis:** parts may have several frames per direction (`walk`, `idle`, `anim`),
   named `_f<K>`; a frame change looks its region up in a packed table, never through a string key;
   the cross-faction two-player page at bake scale 1.0 stays at most 3584 px tall (§4).
5. **Walking** advances by distance travelled, not by time (§5).
6. **Fog and own state:** life shows only what the view already shows for that row; low power and
   `harvest_mode` drive life on own rows only (§6).
7. **`STRIKE` event** `[5, building id, x, y, kind, owner, landing tick or 0, 0]` (§7).
8. **Numbers in data:** every life number is in `LifeSettings` (`data/life_settings.tres`) or in
   the art's sheet; `reduced` is a flag there, switched by the player in Phase 5 (§8).
9. **Budget:** life costs at most 0.56 ms of main-thread work per frame (10 % of 5.6) on the phone
   card and adds at most 2 draw calls (3 during a strike), pinned by headless tests on the base
   arena (§9).

## Decision

### 1. View and art only
- The sim, its state, its hashes and its kernels do not change, except §7's event (not state).
- A life effect reads the published snapshot (and its events in `runner.ticked`), never the World
  (ADR 0012 §3), and writes only view nodes.
- **No life moves a node that something else reads:** a rig's and a building's node position (the
  y-sort key, the pick centre, the bar anchor) stays the projected sim position. Recoil, rock and idle
  shake move child sprites (`Hull`, `Turret`, `Head`) by an offset; poses change regions. Idle life
  never changes the facing the hull shows by more than its own frames, so nothing reads as an order.

Note (2026-11-29, P810, ADR 0060 §10; the text above stays as accepted): a docked tanker's rig is
drawn at its refinery's bay point, at most `dock_view_milli` (600) from its sim position, side-on,
and blends back as it drives off. This is the one exception to "life never moves a rig's node".
Row P800.

### 2. The life clock and variation
- `LifeClock.ms(snap, alpha)` = `(snap.tick + alpha) x 1000 / Sim.TICK_RATE`, a view float. An
  event of tick `t` is born at `t x 1000 / 15`; its age is the clock minus that, **clamped at 0**. In
  the frame that first shows a tick, alpha is near 0, so an event's effect starts at age about 0.
- **Why match time:** it stops with the match (`MatchRunner.paused`, the app in the background), so
  a paused game freezes mid-step (answer 4); it is the same at the same tick on every device and
  frame rate, so a replay or a second viewer sees the same pose at the same tick (up to alpha
  sampling); and a test sets tick and alpha instead of faking a clock. **Rejected:** the frame clock
  (life would run on in a pause and differ per device).
- **Resume:** in WORKER mode the runner restarts alpha at 0 in the first frame after a pause or a
  background (`MatchRunner.paused`'s comment), so the clock can step back by up to one tick. Every
  age is clamped at 0 and every per-row accumulator moves only forward (§5), so nothing plays
  backwards or goes negative; P136 pins it.
- Existing frame-clock users (`EffectsLayer`, hit times, move marks, the HUD) keep their clock; this
  ADR changes none of them.
- **Variation:** `LifeClock.mix(id, salt)` is a 31-bit integer mix (multiplications by odd
  constants and xor-shifts, masked), pinned by golden values in a test. A periodic life effect
  (idle pose, look-around, head sweep, emitter) picks its phase and its window in each cycle from
  `mix(id, cycle)`, so it is stateless, desynchronised per entity and replays alike; its tests assert
  exact counts for fixed id sets. No `hash()` (its output is not part of any contract), `randi`,
  `randf`, `RandomNumberGenerator`, `CPUParticles2D` or `GPUParticles2D` in life code;
  `tests/view/test_life_purity.gd` scans the life files for them and for `Time.`.

### 3. Where life draws
- **On existing sprites** (`UnitLayer`, `BuildingLayer`, with the per-row state in a helper,
  `RigLife.gd`, carried by `UnitLayer`'s merge by unit id like the hit times): turret and head
  recoil, hull rock, idle shake, head sweep, turret look-around, squad walk and idle poses. A write
  happens only when the quantised value changes (a region index, an offset rounded to 0.5 world px).
- **One `Anim` child** (`Sprite2D`, a region of the same atlas, white) for each building whose sheet
  has an `anim` part, made in `BuildingLayer._make` and freed with the building: never per frame.
  It draws right after the `Body` in the building's node, so it sorts with the building.
- **Three pooled layers** under one `LifeFx` (`Node2D`) that `scenes/main.tscn` gets once, between
  `DecalLayer` and `WorldSort`; `LifeFx` makes its children in code, so later rows add a layer
  without touching the scene. Each is a ring of slots in packed arrays drawn in one `_draw()` from
  one texture (`EffectsLayer`'s pattern, ADR 0011 §3): no object per effect.

  | z | Layer | What | Why there |
  | --- | --- | --- | --- |
  | 3 | `GroundFx` | dust behind vehicles, track marks, wrecks | on the ground under every sorted object; before `WorldSort` in the tree, so rings (z 3) draw over it; under the fog (z 4), which dims it |
  | 25 | `AirFx` | stack smoke, steam, flare and damage flame, muzzle smoke, exhaust, sparks | over every sorted sprite, under the bars (30) and projectiles (40) |
  | 55 | `StrikeFx` | the superweapons' launch and the effect from the sky | over the effects (50), under the ghost (60) and the strike marks (65) |

- **Accepted draw order:** `GroundFx` at z 3 draws over the unit shadows (z 2) and the building
  shadows (z 1). Dust lies on the ground and over a shadow is right; a track mark or a wreck over a
  cast shadow is a small error that saves a call. If the phone check minds it, marks and wrecks
  move to a second node at z 2 before `WorldSort` (one more call).
- **Quotas.** A ring is split into fixed slot ranges per kind; a kind overwrites only its own oldest
  slot, so a long-lived kind is never pushed out by a busy one:

  | Layer | Kind | Slots | Bound behind it |
  | --- | --- | --- | --- |
  | `GroundFx` | dust | 48 | one puff per `dust_every_milli` of travel per vehicle in view, life 0.6 s |
  | `GroundFx` | track marks | 32 | in view only, life 2.5 s |
  | `GroundFx` | wrecks | 16 | life 20 s; the 17th oldest goes first |
  | `AirFx` | emitters (stack smoke, steam, flare) | 80 | `emit_ms` at least 500 and life at most 2 s: at most 4 live per emitter, 20 emitters in view |
  | `AirFx` | damage smoke and flame | 24 | at most 2 points per building in view |
  | `AirFx` | muzzle smoke, exhaust, sparks | 24 | life at most 0.5 s |
  | `StrikeFx` | launch, fall, net | 8 | at most two strikes at once |

  A row that does not exist yet keeps its slots unused (no slot is lent across kinds).
- **Textures:** `GroundFx` and `AirFx` draw `assets/art/svg/fx/life_atlas.svg`, `StrikeFx` draws
  `assets/art/svg/fx/strike_atlas.svg`; hand-written SVG, normal imports at scale 0.5 like
  `effects_atlas.svg`, none on the sorted world's page.
- **Draw calls:** `GroundFx` 1, `AirFx` 1, `StrikeFx` 1 or 2 while a strike plays (quads and the
  net's lines), 0 when empty. The forecast of ADR 0023 §2 becomes 16 (14 + 2), about 22 in the worst
  moment (19 + 3), under the trigger of 40.
- **Not used:** shaders or materials on sorted sprites and per-sprite `modulate` in `WorldSort`
  (either splits the one batch, ADR 0023 §2); Particles nodes (a node per emitter, their own
  randomness); a second atlas page for life frames (it would interleave in the sort).

Status note (2026-11-03, the docs row after wave y; P141 #289, 64f0402, as merged; the text above
stays as accepted): `StrikeFx` draws its quads from the strike atlas and each net of light with two
`draw_multiline` calls (the dark edge and the light line), four while the net settles (the
interior and the ring of its boundary cells fade apart, `net_settle_ms`), against the 1 or 2 calls
forecast above. If each call is a draw call, the worst moment is about 25 instead of about 22,
still under the trigger of 40; P146 and P147 count it on the base arena and the phone card.

Status note (2026-11-03, P26ar docs; ADR 0028 §6 accepted 2026-11-03; the table above stays as
accepted): the `AirFx` row "damage smoke and flame | 24 | at most 2 points per building in view"
becomes a **damage ring of 64 slots of its own** (`damage_slots`), drawn in the same `_draw` from
the same texture: soot, fire and sparks by stage, from the sheets' `damage` points of buildings
(two each) and vehicles (one per hull frame), not from `mix`-chosen roof points. When it is full
the oldest puff goes. `AirFx` then holds three rings: emitters 80 (P145), damage 64 (P148), muzzle
and exhaust 24 (P149). A vehicle's flame and smoke over a building in front of it is accepted (ADR
0028 §6); its scar and loose part are sprites on the sorted world's page (ADR 0028 §4), not in
`LifeFx`.

Status note (2026-11-04, P26as; ADR 0029 §6 accepted 2026-11-04; the table and the note above stay
as accepted): the quotas of `AirFx` become **emitters 80 (P145), damage 80 (P148; the 24 above and
ADR 0028's 64 are replaced; it also holds the smoke and embers over a crater after a collapse),
muzzle 24 (P149), collapse 40 (P165: the collapse's flash, fire, dust and debris) and hit 16 (P166:
the hit flash and its chips)**, 240 quads in all, each a ring of its own (`FxRing`) in the same
`_draw` from the same texture; when a ring is full its oldest puff goes. The sizes hold the life
layers' worst moment inside §9's 0.56 ms (ADR 0029 §10).

Status note (2026-11-13, P200b, the lead; ADR 0035 §7 accepted 2026-11-09; the text and the notes
above stay as accepted): the forecast in "Draw calls" above (16, about 22 at the worst moment)
becomes **18** in an ordinary moment, **19** while a strike is aimed or in flight and **about 25**
at the worst moment: `MapEdge` and `WorldGrade` add one call each, and the health bars' tick pass
one more at the worst moment (ADR 0035 §7; plan row P216 sets the perf card's constants). The
status note of 2026-11-03 above (the strike net's `draw_multiline` calls) stands as it is and is
not added into these figures. The life layers' own calls are unchanged: the polish's flash frame
and impact dust use the existing `EffectsLayer` slot and `GroundFx`'s dust ring (ADR 0035 §6).

### 4. Art: the frame axis and the atlas budget
- **The frame axis** (the generator, art-director): an `ArtPrim` may carry `group=<name>`; an
  `ArtModel` may list poses, each a part (`walk`, `idle` or `anim`), a frame count and, per frame,
  moves of named groups (an offset, and a turn about one axis through a pivot). The generator draws
  each pose frame with today's projection, light and shadow rules. `IsoSheetDef` gains `frames`
  (per part; 1 for every part of today), `stride_milli` (a squad's ground travel per walk cycle),
  `anim_ms` (an `anim` part's frame time), `emitters` (kind and point, px, of each smoke, steam,
  flame, exhaust or launch point, per hull frame for a unit, once for a building) and `marks`
  (`tracks`, `wheels` or none, from the model's running gear; the snapshot carries no move class). A
  frame of a part with more than one frame per direction is named `<type_id>_<part>_d<NN>_f<K>.svg`
  (K from 0); a building's `anim` part has no direction (`fossil_radar_anim_f0.svg`). Today's files
  keep their names and bytes.
- **The bake reads the axis before any art uses it.** Today `IsoAtlas._collect_sheet` asks
  `sheet.path(part, dir)`, which has no frame, so a multi-frame part would log "no SVG text" (and
  `push_error` fails every suite). P137 teaches the bake and `WorldSort` the axis, and no art row
  commits a multi-frame part before P137 has merged.
- **No string per frame change.** Today `WorldSort.show_frame` → `IsoAtlas.region` builds a
  `StringName` key with `%` formatting on every call; with poses and animations that would run 15 to
  20 times a frame. P137 resolves a base index for (art id, part, direction, player) when a sprite is
  dressed or its direction changes, and a frame change reads `regions[base + frame]` from a packed
  `Rect2i` table; a test fails if a frame change builds a string key.
- **The sets:** each squad gets `walk` (4 frames) and `idle` (2 frames) in its 8 directions; the
  standing frame stays `hull`; shadows are not posed (the standing shadow serves every pose). A
  building's `anim` has at most 16 frames, cropped to the moving element and anchored at the
  footprint centre, so it needs no mount. A moving part of a vehicle (the tanker's pump arm, later)
  is a cropped overlay on a sprite the rig already has (a tanker has no `Turret`), never a second
  set of full hull frames. The fx sheets are hand-written (above).
- **Budget rule:** with every life frame, the sorted world's page for the cross-faction two-player
  match (Derrick League and Lumen Accord in their key triads) at `bake_scale` 1.0 is at most
  **3584** px tall (7/8 of 4096), leaving 512 rows for later types; mirror matches are smaller. A set
  that would pass it is cut (fewer frames, tighter crops) before any bake scale drops.
  (Note of 2026-11-11, P237: the cast shadows now lie on a second page with the same budget, and
  this page is the sorted world's; ADR 0036 section 15's P237 note says how, and that Michael allows
  3840 on the sorted page only when a row needs it.)
  `tests/view/test_iso_atlas_budget.gd` (P137) computes the page with `IsoAtlas.page_size` (no
  raster) from the committed sheets and pins it.
- **Estimates** (two replicas of `RuntimeAtlas.layout` over the committed sheets, the architect's
  with conservative crops and the lead's reviewer's; P137 measures the real page). The page is
  always 4096 wide:

  | Page height at bake scale 1.0 | Cross-faction | Mirror (Derrick) | Mirror (Lumen) |
  | --- | --- | --- | --- |
  | today | 2682 | 2196 | 2226 |
  | + walk (4 x 8 per squad) | 2918 to 3004 | about 2472 | about 2554 |
  | + idle (2 x 8 per squad) | 3060 to 3164 | about 2632 | about 2718 |
  | + building `anim` parts (cropped, at most 16 frames) | about 3350 to 3450 | about 2840 | about 3110 |

  The page's GPU memory (RGBA8, no mipmaps) grows from about 44 MB to at most 56 MB in the
  cross-faction match, inside ADR 0023 §2's 64 MB. The baked slots grow from 480 to about 720, so
  the bake takes about half as long again: P137 reports `atlas_bake_ms` (desktop and the web
  preview) and P147's phone card reports it on the phone.
- **Colours:** life fx are no team colour. Flames are yellow-white (hue at least 46°) and smoke and
  dust are greys, so nothing in them falls in the Derrick League's key band (1.6° to 45.3°, ADR 0023
  §5) and a fire never reads as team colour. Team-coloured parts that move (a rotor's tips) stay in
  the key triad on the atlas like any frame.
- Note (2026-12-15, P781, ADR 0059 answer 2; the text above stays as accepted): the shader's flames
  (P771: damage, collapse and vehicle fire, the stack flare, the gas jet, and P773's fireballs) are
  realistic orange: the outer flame orange-red, the core yellow-white, and at most 25 % of a flame's
  opaque texels in the 1.6-45.3° band at saturation 0.30 or more (`test_fx_flames.gd` measures it).
  The rule of hue at least 46° above now holds only for the SVG flames, which draw under reduced
  effects. Smoke and dust stay greys (the baked flipbooks, ADR 0059 §3).
- **Originality** (ADR 0023 §13): the superweapon looks are a falling **bore lance** for the Deep
  Bore and a falling **net of light** for the Blackout Array (answer 5). Not used: a beam or column
  from orbit (C&C's Ion Cannon), a missile rising out of silo doors (C&C's and StarCraft's nuclear
  launches), lightning, a mushroom cloud. The "radar dish" Michael asked for is the Signal Mast's
  slatted antenna panel and the Relay Tower's array faces turning, as modelled in P103 and P104,
  never a dish on a dome (svg-art-style bans "a dome on a radar tower").

Status note (2026-11-03, P26ar docs; ADR 0028 §3 and §4 accepted 2026-11-03; the text above stays
as accepted):
- **A damage stage is a part, not a frame.** A building's stages are two one-frame parts with no
  direction, `dmg1` and `dmg2` (`<type_id>_dmg1.svg`), each a top patch with its own size, and
  `IsoSheetDef.cuts`; the frame axis is unchanged (its frames share one canvas per part).
- **The page rows spent:** the patches of about 30 % of the body height take about 268 of the 318
  rows left after P143 (estimate 3534 of 3584 for the cross-faction page), so about 50 remain for
  P153 and P154. The neutral overlay sheet (`assets/art/svg/damage/damage_sheet.tres`, loaded from
  `IsoAtlas.NEUTRAL_SHEET`; its frames found through `IsoSheetDef.root`) is estimated at 0 px. The budget rule of 3584 and the "cut before a
  bake scale drops" rule stand; ADR 0028 §3 lists the fallback order. (Amended 2026-11-03: ADR
  0028 §3's amendment makes the patches deeper, down to half the body at stage 1 and nearly the foot
  at stage 2; P158's first pass measured 3376, its rework measures the page, and a fallback past
  3584 is the lead's and Michael's choice. Chosen the same day: the damage patches alone are baked
  at `IsoAtlas.DAMAGE_SCALE` (0.75) of the bake scale, ADR 0028 §3's second amendment; this
  amends the "before any bake scale drops" rule for those parts only.)
  (Note of 2026-11-29, P728: mission-only sheets, the captives, are off this page unless a
  mission's build names them; the budget and its pins count the skirmish page. See ADR 0056 §18.)

### 5. Walking without sliding feet
- A squad shows `walk` while it moved in the last tick by at least half its type's step (the hull's
  own rule in `UnitLayer`), `hull` (standing) or an `idle` frame otherwise.
- The walk frame is `floor((travel + phase) / (stride_milli / 4)) mod 4`: `travel` is the row's
  ground distance in milli, accumulated as `|cur - prev|` once per new snapshot tick plus `alpha`
  times the last step inside the tick (never less than the value last shown); `phase` is
  `mix(id, 0) mod stride_milli`. So the cadence follows the speed (a faster squad steps faster), it
  stops at once with the unit, and it does not depend on the frame rate. A frame that skips ticks
  (catch-up) loses those ticks' travel: a phase hiccup, never a slide.
- `stride_milli` is the art's (generator, per model); a data test pins the cadence of every squad of
  both rosters at 1.5 to 3.5 walk cycles per second at its `type_speed`.
- Inside one frame the three figures of a squad step out of phase (the art offsets each figure's
  pose by one frame), so a squad never marches in lockstep.

### 6. Fog and own state
- Life on a rig or a building's sprites is drawn only when the rig or building is (`UnitLayer`'s and
  `BuildingLayer`'s rules); a hidden enemy rig changes nothing on screen.
- **Life shows only what the view already shows for that row:** positions and movement, `hp` of a
  shown row (its bar), `target_row` (today's turret aim follows it for every shown rig), a shown
  enemy site (ADR 0026 §9's badge) and a shown enemy building's blackout (`HealthBarLayer`'s offline
  glyph, ADR 0023 §10). So a building's animation holds while it is a site or offline, for own and
  shown enemy buildings alike.
- **Own state drives own rows only:** the half-rate animation on low power reads the local player's
  `power_made` and `power_used` and applies to the local player's buildings; an enemy building's
  animation never depends on its owner's power. `harvest_mode` drives the tanker's pump arm on own
  tankers only. No life reads `order`, `cargo`, `queue_*`, `credits` or `ready_tick` of an enemy.
- A layer effect is born only where the local player sees its source tile in that tick's fog (own
  rows always), as `EffectsLayer` does, and then lives out its time (at most 2.5 s; a wreck 20 s on
  a tile that was seen). An emitter on an enemy building emits only while `BuildingLayer.is_shown`
  says so; a last-seen ghost (z 5) has no life.
- **Superweapons:** the launch shows at a building the local player is shown; the rupture's falling
  lance is drawn for every player (its warning already is, ADR 0023 §10, so it reveals nothing); its
  burst and crater keep P112b's rule (the point's tile seen). The blackout's falling net shows where
  the local player sees the point's tile or fired it; the offline glyphs keep their rule and show at
  once (answer 6).

### 7. The `STRIKE` event (amends ADR 0007 §10)
- `World.Event.STRIKE = 5`: `[5, building id, point x, point y, kind, owner, landing tick, 0]`,
  appended by `Strike.apply_superweapon` for every **accepted** `SUPERWEAPON`, after the point is
  clamped (so it is the point the sim uses). `kind` is `Strike.Kind` (1 rupture, 2 blackout); the
  landing tick is the rupture's `strike_tick` and 0 for a blackout. A dropped command writes none.
- It is written in COMMANDS, in command order beside the `SPAWNED` record a `PLACE` already writes
  there (`add_building` goes through `add_unit`), so before the tick's IMPACT, SHOT and DIED
  records. Combat's header comment ("the first `events` writer of a tick is `advance_projectiles`")
  has been stale since `PLACE` wrote a `SPAWNED` in COMMANDS; P133 corrects it. `events` is not
  state: no hash, golden, `STATE_FORMAT` or snapshot list changes, and no kernel writes events in
  COMMANDS.
- **Why:** the blackout keeps no point (§Context), and both launches need the building. **Rejected:**
  storing the blackout's point as state (a hashed column and a re-pin for a view need); inferring it
  from the buildings that went dark (wrong when none is in range, and a leak of which ones did).

### 8. Numbers in data, and reduced effects
- **`game/view/LifeSettings.gd`** (a `Resource`) and **`data/life_settings.tres`**, as
  `InputSettings` and `data/input_settings.tres`: view-only, never loaded by `game/sim`, not in
  `defs_hash`. Every life consumer (`UnitLayer`, `BuildingLayer`, `RigLife`, `LifeFx` and its
  layers) has `@export var life: LifeSettings`, which falls back to
  `preload("res://data/life_settings.tres")` when unset; `LifeFx` hands its own to the layers it
  makes; tests pass their own instance. So every number is reachable without a scene edit, and
  Michael can tune or turn off one effect in the `.tres`.
- **What lives there:** per weapon id (dictionaries like `EffectsLayer.flash_px`): `recoil_px`,
  `rock_px`; the recoil times `recoil_out_ms`, `recoil_back_ms`; rigs: `shake_px`, `shake_ms`,
  `look_every_ms` and `look_ms`, `sweep_frames` and `sweep_ms`, `idle_after_ms`, `idle_every_ms`
  and `idle_ms`; `GroundFx`: `dust_every_milli` and lifetimes; `AirFx`: `emit_ms` per emitter kind
  (at least 500), lifetimes, drift, the damage thresholds; `StrikeFx`: `launch_ms`, `fall_ms`,
  `net_land_ms`; the quotas of §3; `low_power_rate` (0.5); and `reduced`. The art's own numbers
  (`stride_milli`, `anim_ms`, `emitters`, `marks`) are in the sheets the generator writes.
  STYLE.md's "Life effects" table documents the looks; the `.tres` is where the numbers live.
- **Reduced** drops the ambient: dust, track marks, wrecks, idle shake, look-around, head sweep,
  stack smoke, steam and flare flames, exhaust, muzzle smoke, the factory puff. It keeps what tells
  the player something: recoil, walking, idle poses (one region write in seconds), building
  animations (they hold when a building is offline or a site), damage smoke and flame, construction
  sparks and the superweapon effects (answer 3).
- **Who writes `reduced`:** nobody during a match, with one carve-out: P147's dev card toggle on the
  perf arena. On a change every life layer empties its rings, and `RigLife` sets the offsets it owns
  back to zero (one write per offset sprite), so no effect is left frozen mid-life. The player's
  switch comes with Phase 5's settings screen, saved in `user://settings.cfg` like `[hud] haptics`
  (ADR 0025) and read at match start; no automatic switch.

Status note (2026-11-03, the docs row after wave y; Michael's decision of 2026-11-03 after P140's
phone check; the text above stays as accepted): **a standing vehicle never shakes.** The idle shake
looked like the tanks jumping; Michael wants a gentle engine rumble only while a vehicle drives,
and a standing one keeps its turret look-around ("stå utålmodigt at dreje lidt med kanon hovedet",
stand impatiently turning the gun head a little). P140b (#286, 79d1b27) does it: a vehicle
rumbles (`Hull` and `Turret` shift by up to `drive_shake_px` per axis, a new offset at most once
per `drive_shake_ms`) only while it moved at least half a step in the last tick and its order is
not `IDLE`; a creep under half a step, or a separation push on a unit with no order, neither
rumbles nor counts as standing. `shake_px` and `shake_ms` above are now `drive_shake_px` (0.5)
and `drive_shake_ms` (80); "idle shake" in §1, §3 and "Reduced" means this rumble, which
`reduced` still drops. The look-around and the head sweep are unchanged. Michael's phone test of
64f0402 accepted it ("Test ok", 2026-11-03).

Status note (2026-11-03, P26ar docs; ADR 0028 §7 and §9 accepted 2026-11-03; the text above stays
as accepted):
- **Reduced** also keeps the damage stages: the building patches, the vehicle overlays and the
  ghost's stage, with the damage smoke and the fire it kept already. It drops the damage **sparks**.
  On the switch the ambient rings empty as before; the damage ring keeps its puffs.
- **"The damage thresholds"** of `AirFx` above are the two stages, `damage_stage_percent` ([50,
  25]) in `data/life_settings.tres`, one function for buildings, vehicles and `AirFx`
  (`BuildingDamage.stage_of`); the field list grows by ADR 0028 §9's (`damage_writes_per_frame`,
  `damage_building_writes`, `damage_loose`, and for P148 `damage_emit_ms`, `damage_life_ms`,
  `damage_vehicle_fire_scale`, `damage_slots`).
- **Building animations at stage 2** (Michael, 2026-11-03, ADR 0028 §3's third amendment): a
  building under 25 % hp hides its `Anim` child, so "building animations (they hold when a building
  is offline or a site)" above and §6's hold rule gain a third case: hidden at stage 2. At stage 1
  it runs; a defence's `Head` stays.

Status note (2026-11-04, P26as; ADR 0029 §6 and §8 accepted 2026-11-04; the text and notes above
stay as accepted):
- **Reduced** also keeps the fire's glow on the burning points, the hit flash and the collapse's
  flash, explosion, sink and dust. It drops embers, hit chips, collapse debris and the smoke over a
  crater, besides the sparks.
- **The thresholds** are one list per kind: `building_stage_percent` ([67, 34]) and
  `vehicle_stage_percent` ([50, 25]) replace `damage_stage_percent`.
- **Building animations at stage 2** follow their carrier (ADR 0029 §3, replacing the third case
  above for stage 2): hidden only where the KRITISK pose has felled the carrier (`anim_kritisk`; a
  sheet without the field hides it).

Status note (2026-11-15, P500b; ADRs 0042 and 0043 accepted by Michael, 2026-11-15; the text and
notes above stay as accepted): the player's **Reduced effects** switch is in Phase 5's Settings
(plan row P526). It is stored in section `settings` of the one save file `user://save.cfg`
(`SaveService`, ADR 0042 §1), not in `user://settings.cfg`, and still read at match start: nobody
writes `reduced` during a match. A change made in Settings, also when Settings is opened from the
pause menu, takes effect with the next match. The same switch turns the intro into a plain fade
(ADR 0043 §2) and the menu slides into cuts (ADR 0043 §3). Sounds are not life effects; `reduced`
does not touch them (ADR 0041).

### 9. Budget and proof
- **Work:** life costs at most 0.56 ms of main-thread work per frame on the phone card, judged by
  the card with life full and reduced (P147). Life files cannot read `Time`, so the card times the
  life calls in their callers (`UnitLayer._process`, `BuildingLayer._process`, `LifeFx`'s children
  as the card's own probes); a difference of 0.56 ms between two whole phone runs is inside the
  noise. No timing runs in a session (CLAUDE.md, Token budget).
- **Headless bounds** (each row's suite, and P146's combined test on the base arena scenario
  `data/scenarios/perf_bases.tres`: 150 mobile rows, 28 buildings of both factions, both strikes
  inside 900 ticks, ADR 0023 §14; the scenario P93c moves the perf arena scene to):
  - no node and no object made per frame or per effect after warm-up (node and object counts flat
    over 900 ticks with frames between them); `Anim` nodes = the animated buildings;
  - sprite writes per frame counted by a test hook in `RigLife` and `BuildingLayer`: at most 60 on
    average and 150 in any frame;
  - each kind's slots never above its quota (§3); quads drawn never above the ring;
  - each life layer draws from one texture; `LifeFx`'s draw items are counted (the stand-in for
    calls, ADR 0023 §14);
  - the frame path of every life file allocates nothing (the source scan of
    `test_effects_layer_frames.gd`), a frame change builds no string key (§4), and no life file
    reads `Time`, `randi`, `randf` or `RandomNumberGenerator` (`test_life_purity.gd`).
- Layer effects are born only for sources inside the camera's view rect grown by one tile, so a
  big off-screen battle costs no slots.

Note (2026-11-13, P200b, the lead): the draw-call forecast that ADR 0035 §7 amends is in §3
("Draw calls"); its dated note is at the end of §3. This section's budget is unchanged.

## Consequences
- The battlefield moves: turrets kick, squads walk and shift, buildings turn, spin, smoke and burn,
  and both superweapons get a launch and a fall from the sky, at about 0.5 ms a frame and two draw
  calls, with no sim change but one event.
- Replays and a second viewer see the same life at the same tick; a paused match freezes it.
- The atlas page grows by about a quarter and the bake by about half; the 3584 rule leaves room for
  Phase 4's types, and P137's test fails the first art row that breaks it.
- The art generator gains poses: more model work per type (P139, P143), deterministic as today.
- `UnitLayer.gd` (708 lines) and `BuildingLayer.gd` (470) grow only by calls into `RigLife.gd`;
  the logic lives in the helper so neither nears gdlint's file length.
- Amends: ADR 0007 §10 (`STRIKE`); ADR 0023 §2 (z table rows 3, 25, 55; forecast 16; building
  animations and damage smoke are no longer "not Phase 3") and §5 (frame names; "out of Phase 3:
  building damage states and animations" withdrawn for what this ADR adds). P132 wrote the dated
  notes in ADR 0007 and ADR 0023; the lead's P26aq applies the svg-art-style text.

Status note (2026-11-03, the docs row after wave y; the text above stays as accepted): "grow only
by calls into `RigLife.gd`" did not hold. `UnitLayer` (916 lines on `main` at 64f0402) keeps the
loop that writes the kicks (P136) and the idle gates (who stands, who drives: the move, order,
target and armour checks) with the loop that writes the idle offsets (P140, P140b, P142);
`BuildingLayer` is at 673. The per-rig state and its steps are in `RigLife.gd` (590). gdlint's
1000-line limit is the watch for lane V1's later rows (P153, P154): a row that would cross it
first moves those loops into `RigLife`.

## Alternatives considered
- **Particles nodes** (`CPUParticles2D`): a node per emitter, their own random seeds (life would
  differ per replay), and per-node cost; rejected for pooled rings.
- **Shaders for shake, recoil and animation:** a material per sprite splits the sorted world's one
  batch; rejected.
- **Life state in the sim** (an animation phase column): rule 1, and a hash for a look; rejected.
- **A second atlas page for life frames:** splits the y-sorted batch wherever the two pages
  interleave; rejected while the budget rule holds.
- **The frame clock for life:** runs on in a pause, differs per device; rejected (§2).
- **Script exports for the life numbers** (`EffectsLayer`'s way): `LifeFx` makes its layers in code
  and `RigLife` is a helper, so no scene could set them; rejected for `LifeSettings` (§8).
- **Smoke as sprites in `WorldSort`:** sorts exactly, but needs baked-alpha frames on the page and a
  node per puff; `AirFx` at z 25 draws smoke over units in front of a building, which reads as smoke
  in the air; accepted as the cheaper way.

## Questions for Michael (answered 2026-11-02)
The six questions and their recommendations are in the plan's questions section; Michael took every
recommendation (answers above).

## Amendment (2026-11-29, P740): the budget per match class and a lit-only relief band
Status: **proposed** (architect, branch `claude/atlas-budget-plan`, base `main` at de2a2026).
Plan: `docs/plans/2026-11-29-atlas-budget.md` (rows P740-P745). This section changes no accepted
line above. Once it is accepted, it wins where it differs from §4, ADR 0036 §15's P237 note, ADR
0053 A5 and A6 (the dim copies) and ADR 0055 §9 (the band's cap and its `self_modulate` lever).
The acceptance row writes their dated notes.

**In short, for Michael:** the y-sorted page is nearly full on relief maps. Each relief piece is
stored twice, once lit and once darkened for the fog. We keep one copy and darken it while it is
drawn. The result looks the same, costs nothing per frame, still draws in one call, and frees
about 340 of the page's rows. Tests then check every kind of match the game can start (flat
skirmish, relief skirmish, each mission) instead of one sum. Your 3840 allowance stays unused.

**Context (measured, plan's tables).**
- The cross-faction frames take 2768 rows. The relief band takes 764 on `main` and 798 with
  P688c's corner pieces, so the page is 3566 of 3584.
- Lit only, the same band is 454 rows.
- In a y-sorted parent, alternating `modulate` or `self_modulate` costs one draw call per switch
  (150 of 150), as do two alternating textures. A colour on the draw command (a `_draw()` call or
  a `RenderingServer` canvas item's rect) keeps one call.

### A1. The rule is per match class
The 3584 rows (7/8 of 4096) hold for the **whole** sorted page of every match the game can start:
the frames of the sheets that match can show plus the relief band its map draws, for the
cross-faction pair and both mirrors, at bake scale 1.0.
- **Flat skirmish:** the sheets of the faction rosters, the neutral sheet and the select sheet.
  No band.
- **Relief skirmish:** the same frames, plus the band `WallLayer.load_pieces` builds for each
  look that ships a kit (the standard kit included). Relief-only frames, such as P687d's lifted
  shadows, count here only.
- **Mission:** each scenario of the mission catalog, with its own art ids (`WorldSort.art_ids`:
  spawns, roster, faction rosters), plus the band when its map has relief. Until the first
  mission scenario exists: every sheet, `mission_only` included, plus the band.
- The tests compute each class from the committed files (no raster) and pin it. A row that passes
  a class's budget stops there, as §4 says for frames.
- What a match shows is what its scenario registers. A `mission_only` sheet's type is in no
  faction roster, so no skirmish bakes it. A mission registers only the types it can show,
  including the types it unlocks later.

### A2. The relief band only where the map has relief
The band is baked only for a map whose `MapDef.relief` is set (P691's opt-in). A flat match bakes
none, so it keeps its 816 rows.

### A3. The band is lit only; the dim state is a draw colour
- Each relief and wall piece is baked once, lit.
- A cell's pieces are canvas items under the row node of ADR 0053 A4, in today's draw order.
  - The dim state is the colour `(k, k, k, 1)` on the draw command, with `k = 1 - wall_shade / 255`:
    the multiply `Image.adjust_bcs` bakes today.
  - Hidden is not visible.
  - The item modulate stays white, there is no material, and `clip_uv` is off, as a `Sprite2D`
    has by default.
- This supersedes A5 and A6's "a copy baked with the fog's black". It also withdraws ADR 0055 §9's
  "dim by `self_modulate`", which breaks the batch.
- The band's run-time cap (`WALL_BAND_ROWS_MAX`) becomes **640 lit rows**. A1's class sums are
  the budget; the cap is only the bake's sanity bound.
- The pixels match the baked copy within 1/255 per channel. The CI render job proves it, and that
  the sorted world stays one draw call with units between the rows.

### A4. What stays and what is rejected
- **Holds:** one sorted page (ADR 0023 §2, ADR 0036 §15's page rule), bake scale 1.0, no runtime
  material in the sorted world, page 2's own 3584 budget, the `TODAY_*` re-pin rule.
- **The reserve:** Michael's 3840 "only if necessary" (2026-11-11) stays the reserve for the
  sorted page. It is spent only when a row cannot be absorbed by a measured lever. The next
  lever after it is one layout for frames and band (P744). After that, any look trade goes to
  Michael.
- **Rejected:** a second sorted page (+1 call per page switch in the sort, about +90 to +210 on
  relief maps). A budget of the full 4096 (the run-time fit drops the whole match to bake 0.875
  past it, and other triads move the page by up to 40 rows). A 4096 x 8192 page (GLES 3.0 and
  WebGL2 guarantee 2048, and there is no device check or fallback).

### A5. Memory
- 16 KiB per row (RGBA8, no mipmaps, the page as tall as its shelves).
- A3 saves 344 rows (about 5.4 MiB) on a relief match.
- At the 3584 cap the sorted page is 56 MiB, and 60 MiB at the 3840 reserve.
- With page 2 (2602 rows, 40.7 MiB today) and the ground page (at most 8 MiB), that is about
  99 MiB of textures on a relief match after A3. The bake holds about one page of CPU image on top
  while it uploads.

### A6. Tests that guard it
- `tests/view/test_page_classes.gd` (P743): A1's classes, pinned, with one budget constant.
- The data test of `mission_only` against the faction rosters.
- `test_iso_atlas_budget.gd`'s frame pins, as today.
- The band pins (P742), the canvas-item checks (P741: texture, white, no material, at most one
  command per piece on a fog change, owned RIDs back to 0).
- The CI render test (A3).

### Consequences
- P688c fits now. After P742 the relief skirmish page is 3222 rows, and P688d and P687d fit
  without the reserve. The first unit pair after a 16-direction P687d is the first row that needs
  it (forecast in the plan).
- Up to 2,400 relief `Sprite2D` nodes become canvas items. This is ADR 0055 §9's CPU lever,
  taken here for free.
- Missions carry a content rule: register only what the mission can show.

### Implementation notes (P742, 2026-11-29)
- `IsoAtlas.wall_band(walls)` bakes the lit pieces only: the page has no `dim:` key, and
  `wall_region(key)` has no `dim` argument. `IsoAtlas.build` lost its `wall_shade` argument too,
  and `WorldSort`'s cache key no longer holds the shade (the atlas does not depend on it).
- The dim state is `IsoAtlas.state_colour(dim, shade)`: white lit; dim is `(k, k, k, 1)` with
  `k = 1 - shade / 255`, the factor `Image.adjust_bcs` applied to RGB with alpha kept. The item
  stays untinted with no material; `WallPieces.show_region(piece, region, colour)` writes one
  command set when the region or the colour changes and none otherwise. Nothing runs per frame.
- `WALL_BAND_ROWS_MAX` is 640. Measured on this tree (B9's skyline, no P688c): the relief and props band is 368
  rows (716 with the dim copies; 424 on shelves), the walls-and-ramps relief alone 300 (576) and 280 in
  the kit's own pieces (440), the kit's own order 444 (724), and the cross-faction page
  2756 + 368 = 3124 (3472). The plan's 454 includes P688c's pieces.
- `tests/render/render_wall_dim.gd` draws kit pieces (and a synthetic piece with every alpha) with
  the dim colour and with the `adjust_bcs` copy at shades 70, 140 and 200: the worst channel
  difference is 1/255, so the filter path is not premultiplied and P742 does not stop.
