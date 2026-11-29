# ADR 0060: The factory gate, the drive-out and the tanker's unload at the dock

**In short, for Michael:** when a tank is bought, the factory's gate opens, the tank rolls out of
the doorway onto the apron, and the gate closes behind it. When a tanker reaches its refinery, it
parks in the bay, an arm swings over and connects a hose, the oil is pumped with a working light,
then the arm lets go and the tanker drives off. The game rules do not change: the tank still exists
from the same tick as today and you can order it at once (it then drives on from where it is drawn).
The unload keeps today's 1.3 seconds unless you choose a longer one (question 2). You see every
look on the phone preview before it is merged.

Status: **proposed**, 2026-11-29. Written by the architect on branch `claude/exit-unload-plan`
(base `main` at 23ad621b). Plan: `docs/plans/2026-11-29-production-exit-and-unload.md` (rows
P790-P807 for this ADR). Part 3 of the same plan (lithium for Facet) is ADR 0061.

It amends, by dated notes when accepted (the accepted texts stay):
- ADR 0007 §10 (events): `SPAWNED` carries the producer's id in its seventh int (§2).
- ADR 0027 §1 ("life never moves a rig's node"): the drive-out and the dock moves do, for a bounded
  time, so pick, ring and bars follow the drawn unit (§3, §6).
- ADR 0033 §3 (art A4, "a door on both front walls", answered yes on 2026-11-09 but never drawn):
  the factories' and refineries' second door is drawn as part of this work (§5).

## Context
Michael, 2026-11-29 (translated): "add an animation for when you've bought a tank: the gate in the
building opens and the tank drives out of the building. And when the harvester delivers oil there
should also be an animation that makes it more realistic."

### Where a finished vehicle appears today (read on `main`)
- **The tick.** `Sim.step` applies the tick's Commands first (`game/sim/Sim.gd:48-54`) and runs
  PRODUCTION near the end (`Sim.gd:104-107`), then `world.tick += 1` (`Sim.gd:112`). A unit made in
  step T is in the snapshot published after it. The first Command that can name it is applied in
  step T+1's COMMANDS phase, before it has moved.
- **The hold.** `Production.run` spawns a done head through `ProductionSpawn.spawn`; while that
  returns false the item waits at 100 % (`game/sim/Production.gd:58-71`, `:98-104`). The producer
  is the lowest-id complete building of the player that produces the tab
  (`Production.producer_row`, `Production.gd:407-418`).
- **The tile.** `ProductionSpawn.spawn` turns the type's `exit` offset to the building's facing
  (`game/sim/ProductionSpawn.gd:16-21`). `_spawn_from` holds at `max_rows` or `unit_cap`, then takes
  `tile_from`'s tile (`ProductionSpawn.gd:47-64`). `tile_from` walks the footprint's ring from the
  exit, clockwise (counter-clockwise on a transpose map for an EAST or NORTH building), and returns
  the first tile passable for the unit's move class, or (-1, -1) when the whole ring is closed
  (`ProductionSpawn.gd:111-134`). So a blocked exit moves the unit to the next open ring tile, and a
  closed ring holds production. Units never block the ring: passability is terrain and footprints
  only (`World.is_passable`, `game/sim/World.gd:641`).
- **The data.** Heavy Yard and Motor Hall: `exit = Vector2i(1, 3)` on a 3 x 3 footprint
  (`data/units/vehicle_factory.tres:18,21`, `data/units/renew_factory.tres:18,21`): the ring tile
  south of the footprint's middle column.
- **The facing.** `Buildings.facing` picks the side nearest the map centre, a pure function of the
  position (`game/sim/Buildings.gd:28-46`); `turned_at` turns the offset (`Buildings.gd:58-62`). The
  top-left seat's buildings face SOUTH or EAST, the bottom-right seat's NORTH or WEST (ADR 0033 §1).
- **The first order.** `ProductionSpawn._start`: a harvester starts in SEEK; any other unit gets a
  MOVE to its tab's rally point if one is set (`ProductionSpawn.gd:171-183`).
- **The event.** `add_unit` pushes `[SPAWNED, id, x, y, type, owner, 0, 0]`
  (`game/sim/WorldRows.gd:111-124`). The record does not name the producer.
- **The footprint is solid.** `Buildings.add` makes every footprint tile cost 0 for every class
  (`Buildings.gd:83`, `:118`). `FixedMath.line_clear` tests every tile the segment touches, the
  start tile included (`game/sim/FixedMath.gd:94-130`). INTEGRATE tests only the destination, so a
  unit on a blocked tile may step off it (`game/sim/Movement.gd:319-325`).
- **Kernels.** The C++ kernels are FLOW, TARGETING, SEPARATION, INTEGRATE and FOG
  (`native/sim_kernels/src/bind/kernel_*.cpp`; the gates at `FlowCache.gd:147`, `Targeting.gd:104`,
  `Separation.gd:64`, `Movement.gd:360`, `FogUpdate.gd:52`). PRODUCTION, ECONOMY (Harvest) and
  COMMANDS are GDScript only.

### How the factories are drawn today
- **Ironward's Heavy Yard (`vehicle_factory`)** is the 3D-baked faction's building, but the game
  still ships its artgen SVG frames: `assets/art/iso/fossil/bld/vehicle_factory_{hull,dmg2,shadow}.svg`
  and `vehicle_factory_sheet.tres` (parts `hull`, `dmg2`, `shadow`; no `anim`). The bake tool and
  Michael's approved look are on `main` (P644b, #774; P644c, #789), but the PNG atlas path (P644a2,
  branch `claude/p644a2-png-atlas`) is not merged, so no building PNG and no `owned.tres` ship yet.
- Its door is one ArtModel box on the +y wall: `"box hull iron 0 0.86 0.06 1.1 0.02 0.72"`
  (`assets/art/models/fossil/vehicle_factory.tres:24`), under the team lintel, hazard stripes before
  it. It is drawn as a dark face, not as a gate.
- **Facet's Motor Hall (`renew_factory`)** is SVG (artgen) and stays SVG: its tall graphite door
  with titanium slats is at `assets/art/models/renew/renew_factory.tres:40-44`; its sheet has no
  `anim` part either.
- **The `anim` element** (P144, P644c): a building may have one `anim` part, its frames named
  `_f<K>`. The view gives it one `Anim` child and plays it as a **loop** from a per-id phase
  (`game/view/BuildingLayer.gd:29-34`, `:554-575`, `:758-790`; `BuildingAnims.frame_at`,
  `game/view/BuildingAnims.gd:30-32`). The bake writes `<id>_anim_f<N>.png` from the ArtModel's
  `frame_prims(&"anim", f)` (`tools/prerender/BakeBuilding.gd:20-43`,
  `tools/prerender/bake_model.gd:175-192`); detail parts do not follow its poses (ADR 0053's P644c
  note). A gate is not a loop: it opens on an event, holds and closes.
- **Doors on one wall only.** STYLE.md's "Dock and exits" (`assets/art/STYLE.md:1391-1398`,
  `:1481-1487`): every door is on the +y wall. ADR 0033's A4 (a second door on the +x wall) was
  answered yes but its row P195c-2 never merged: the models still have one door.
- **The exit puff.** `GroundFx._exit_puffs` lays a dust puff at the SPAWNED point
  (`game/view/GroundFx.gd:242-268`).
- **The rig.** A unit's rig stands at `prev + (cur - prev) * alpha` (`game/view/UnitLayer.gd:775-783`);
  a new row's `prev` is its own position (`game/core/MatchSnapshot.gd:749-751`), so it appears on
  the ring tile. Taps pick the rig's position (`game/view/UnitPick.gd:101-108`). A building sorts at
  its footprint centre (`BuildingLayer.gd:3-6`), so a unit south of the centre draws in front.

### How a tanker unloads today
- `Harvest.run` (`game/sim/Harvest.gd:51-153`): RETURN gives the order to the dock; an ended order
  within `dock_reach_milli` (1500, `data/rules.tres:30`) of the dock turns to UNLOAD
  (`Harvest.gd:115-135`). UNLOAD pays `credits_per_ore` (25) every `unload_ticks_per_ore` (1) ticks
  (`Harvest.gd:136-146`, `data/rules.tres:26,28`). Empty, it goes back to SEEK with the order to its
  cell in the same step.
- So an Ironward tanker (capacity 500, `data/units/harvester.tres`) unloads for **20 ticks
  (1.33 s)**, a Facet one (450, `data/units/renew_tanker.tres`) for **18 ticks (1.2 s)**, after one
  tick of RETURN at the dock.
- The dock is the ring tile south of the middle column, turned to the facing:
  `dock = Vector2i(1, 3)` (`data/units/refinery.tres:19,22`, `renew_refinery.tres:19,22`;
  `Harvest._dock`, `Harvest.gd:344-353`).
- The tanker stops within one step of its goal (`Movement.gd:325-328`), so it normally stands within
  about 0.1 tile of the dock point; 1500 milli is the crowd margin.
- **The cargo bar (UF1).** `TankerCargo` is a gold bar under an own tanker, shown only while it is
  selected, 8 steps (`game/view/TankerCargo.gd:13-21`, `:115-119`).
- **The Oil Works** (`refinery`, Ironward, SVG today, bake approved): an open dock hopper on the
  front wall with two rust rails and hazard stripes (`assets/art/models/fossil/refinery.tres:21-31`).
  It has `steam` and `flame` emitters (the flare) and no `anim` part.
- **The Fuel Works** (`renew_refinery`, Facet, SVG): a dark dock mouth between titanium rails, two
  `steam` emitters on vent drums (`assets/art/models/renew/renew_refinery.tres:66-68`). ADR 0061
  restyles it as a lithium plant.
- **Own state.** `harvest_mode`, `home` and `order` are own-only for the AI
  (`game/sim/PlayerView.gd:18-22`, `:57`). The view may use them for own rows; enemy life may only
  use what the player already sees (ADR 0027 §6).

## Decision

### 1. The drive-out is view-only (option B), with one event field
The sim places the unit exactly as today. The view draws it rolling out of the doorway onto the
exit tile. Option A (born inside, driving a real exit path) is rejected (Alternatives), unless
Michael picks it (question 1).

### 2. `SPAWNED` names its producer (amends ADR 0007 §10)
- The record becomes `[1, id, x, y, type, owner, producer id or 0, 0]`.
- `ProductionSpawn._spawn_from` writes the factory's or refinery's id; `_spawn_over_pad` the
  airfield's. Every other `add_unit` (scenario spawns, buildings, Carry inserts) leaves 0.
- Events are not state: no hash, no `STATE_FORMAT`, no golden moves. The view needs this because
  `Production.producer_row` cannot be repeated from the record alone (a refinery's free tanker is a
  VEHICLES type made by a refinery).

### 3. The drive-out (view)
- **When.** A SPAWNED record of a vehicle (VEHICLES tab) whose producer shows a drawn door on the
  side it uses, and whose tile is that door's exit tile. Today that is the SOUTH facing only. With
  §5's second door, EAST too. NORTH and WEST are hidden walls: no gate, no slide, today's puff only.
  A unit that the ring walk moved to another tile gets no slide.
- **Where from.** The door's ground point is a new sheet emitter `door` (and `dock` for refineries),
  authored in the ArtModel's `emitters` and carried into the sheet's `emitter_points` by artgen. No
  tool change. The rig starts there, at the door plane.
- **How.** The rig's node is offset toward the door. The offset shrinks to 0 over the time the
  unit's own speed takes for that distance (`type_speed` from the snapshot). It is never longer
  than `exit_slide_max_ms`. The time runs on match time (`LifeClock`), so a pause freezes it.
  - Heavy Yard: about 1.14 tiles. At 73 milli a tick that is 15.6 ticks, about 1.04 s.
  - Motor Hall: about 1.0 tile. At 93 milli a tick, about 0.72 s.
  - On screen at zoom 1 that is about 40 px, 80 px at zoom 2.
- **Orders at once.** The sim unit stands on the exit tile from its first tick and moves as soon as
  an order says so. The view keeps the same shrinking offset, so the drawn tank blends from the
  doorway into its path. There is no jump and no lock on Commands.
- **Pick, ring and bars follow the drawn tank** (the rig's node moves; amends ADR 0027 §1 for this
  bounded case). What you see is what you tap.
- **What does not follow:** shots aimed at it. A shell or tracer aimed at a new tank in its first
  second ends up to 1.1 tiles ahead of the drawn tank. Accepted (Risks).
- **The sort.** The door plane is south of the footprint centre (0.86 tile for the Heavy Yard), so
  the rig already sorts in front of its factory. No sort bias is needed.
- **Fog.** An enemy's slide is born only when its tile is seen, as `GroundFx`'s puff is.
- **Reduced effects:** no slide (the rig stands on its tile as today).
- **Pool:** a fixed ring of `exit_slots` entries (data), overwritten oldest first. No allocation per
  frame.

### 4. Door elements: a one-shot part beside the `anim` loop
- **Parts.** New sheet parts `door` (the +y wall's door) and `door_e` (the +x wall's, §5). Each is
  a short frame set cropped to the door, `_f<K>` frames like `anim`. Frame 0 is the first opening
  step, not the closed door: the hull keeps drawing the closed door. The element is hidden at rest,
  so a building costs nothing while its door is shut. The refinery's arm is the one exception: its
  folded arm is frame 0 and always shown (§7).
- **The view.** A `BuildingDoors` helper beside `BuildingAnims` gives a building with a door part
  one `Door` child. The sequence is open (frames ascending), hold, close (frames descending):
  - The hold lasts while the drive-out or the dock (§6) is running.
  - Timings are `door_open_ms`, `door_close_ms` and `door_hold_max_ms` in
    `data/life_settings.tres`.
  - One region write per frame change. The building's node never moves.
- **Before the tank shows.**
  - An own factory starts to open `door_open_ms` before its head item is due, read from the
    snapshot's own queue progress (own state).
  - If the item is held (unit cap, closed ring), the gate closes after `door_hold_max_ms`.
  - An enemy factory opens on SPAWNED. Its rig is hidden for `door_open_ms`, so the tank is never
    drawn over a closed door.
- **Rules it shares with `anim`:**
  - a site, a blackout (`offline_until`) and damage stage 2 (ADR 0028 §3, third amendment) hide
    the `Door`;
  - placement and last-seen ghosts show none;
  - an enemy door moves only on a seen tile.
- **Reduced effects keeps doors** (they are state cues, as `anim` loops are kept,
  `BuildingLayer.gd:34`).
- **Pipelines.**
  - Facet (SVG): artgen draws the door frames from ArtModel poses (`anim`'s grammar:
    `"door N"`, `"door f group shift|turn ..."`).
  - Ironward: the same ArtModel gives SVG frames now. The bake gives `<id>_door_f<N>.png` once the
    PNG path ships (P644a2). The bake's `anim` path is widened to door parts, and detail parts with
    a door `group` follow its poses (P795).
  - Both are our own models (ADR 0046, all rights reserved).

### 5. The second door (ADR 0033 A4, already answered yes)
- The Heavy Yard and the Motor Hall get a gate on the +x wall at the EAST exit cell, (3, 1) turned
  (ADR 0033 §1's table). The Oil Works and the lithium plant get a second bay there too.
- The view picks `door` for SOUTH and `door_e` for EAST.
- NORTH and WEST stay hidden walls. A unit there appears behind the building as today. A3 (a view
  per facing) stays rejected for the page budget.
- Barracks are out of scope (squads are not tanks; the lead's follow-up list).

### 6. The dock (view)
- **Docked** means:
  - for an own tanker: `harvest_mode` UNLOAD, with `home` naming the refinery;
  - for any other tanker: public facts only. It stands still (`prev == cur`) within
    `dock_view_milli` of the bay point of a refinery of its own owner. The bay point is the
    `dock` emitter, turned to the facing as in §3.
- **While docked:**
  - the rig is drawn at the bay point (the offset is at most `dock_view_milli`, blended in over
    `dock_settle_ms`);
  - its hull is turned to the dock's axis: side-on under the arm (recommended, question 4), or
    backing in;
  - the refinery's door element runs its arm sequence (§7).
- **Backing in (only with question 4's B).**
  - Over the last `dock_back_milli` of the approach, the hull faces away from the building as the
    tanker closes in.
  - Own tankers use RETURN. Others use public facts: moving, closing on a dock point of a refinery
    of their owner.
- **Leaving.** When it leaves (own: SEEK; others: it moves), the offset blends out over
  `dock_settle_ms`. Pick and bars follow, as in §3.
- **The cargo bar.** By default UF1 is unchanged: shown while selected. With question 6's yes, an
  own docked tanker shows its bar while docked, so the oil is seen draining. An enemy's bar is
  never shown.
- **Reduced effects:** no snap, no turn; the arm still runs.

### 7. The unload sequence fits today's duration (question 2)
- **Today's 20 ticks (Ironward) or 18 (Facet), plus the RETURN tick:**

  | Step | Time | Frames |
  | --- | --- | --- |
  | Settle and swing the arm out | 4 ticks, 267 ms | folded → over the hatch, 2 frames |
  | Connect | 1 frame | hose down, coupling lit |
  | Pump | the rest of UNLOAD, about 13-15 ticks | 2 frames alternating on `pump_frame_ms`: the pump lamp and a pulse in the hose |
  | Release | from the tick the tanker leaves, `door_close_ms` | the arm lifts as it rolls away |

  The order to drive off is given in the step that empties it (`Harvest.gd:143-146`), so the
  release overlaps the first metres of the drive.
- **Ironward:** an iron boom with a hose drop on the Oil Works' dock roof. The pump lamp is on the
  boom. While pumping, the flare stack burns brighter (§8).
- **Facet** (after ADR 0061's restyle): a white ceramic arm with a pale brine hose. The near
  evaporation pan's brine level shimmers in the pump frames. While pumping, a thin vapour rises
  from the pans (§8). No oil is shown for Facet.
- **A longer unload is a balance change** and is not in this ADR (question 2). If Michael wants
  the full "reverse in, connect, pump, disconnect" at a readable pace (about 3 s), the sim needs
  `dock_ticks` (no payout) at the start and end of UNLOAD in `data/rules.tres`. Row P806 does it,
  with its own tests and re-pins. Its cost is in the plan: about 3-4 % less income at a 6-tile
  trip.

### 8. With ADR 0059 (realistic FX, accepted, on `claude/fx-plan`)
- **Clock.** Every timing here runs on `LifeClock` match time, as ADR 0059 §1 asks. No `Time`, no
  `randi`/`randf`. Variation, if any, comes from `LifeClock.pick`.
- **Draw calls: none added.**
  - Door and arm frames are regions of the sorted page, with no material and no modulate.
  - Fading a rig with `modulate` is not used: the P740 probe measured one call per switch in the
    y-sort.
  - ADR 0059's 20 / 21 / 27 stay.
- **The exit puff stays `GroundFx`'s** (ADR 0059 leaves `GroundFx` out of scope).
- **Pumping effects reuse ADR 0059's hosts.**
  - The Oil Works' flare runs brighter: the `flame` emitter's intensity in its A-shader vertex
    colour, after P771.
  - The lithium plant's pans steam: the `steam` emitter on the smoke and steam flipbooks, after
    P764.
  - Row P804 adds only a per-building rate to `AirFx`'s plan. It merges after P764 and P771, with
    the combined tree verified once.
- **Reduced:** ADR 0059 §5's flag removes the slide, the dock snap and the pumping boost (§3, §6).
  Doors and arms stay.

### 9. Budgets
- **Atlas.**
  - Door and arm frames are cropped to the element: four elements of 3-5 frames each per faction.
  - P279's two 8-frame `anim` loops cost +46 to +67 rows on page 1
    (`tests/view/test_iso_atlas_budget.gd:76-80`).
  - Estimate: +60 to +160 rows on the cross-faction page for all doors and arms. Each art row
    measures it and moves `TODAY_*`.
  - `main` pins `TODAY_CROSS` at 2768 against the 3584 budget (`test_iso_atlas_budget.gd:146`),
    but ADR 0059's Context finds about 48 rows left with PR #790's relief band. So the art rows
    depend on P742 (the lit-only band, -344 rows), unless their measurement shows room.
- **Per frame.**
  - Slides: at most `exit_slots`.
  - Docks: the tanker rows times a cached list of bay points, rebuilt only when `rows_version`
    changes (a handful of refineries).
  - Doors: one compare per building with a door.
  - No allocation per frame (the `test_effects_layer_frames.gd` scan pattern).
  - 150 units at 60 fps is unaffected: no new nodes per unit, and no work for a unit that is
    neither new nor docked.

### 10. Landscape, portrait and zoom
- **Orientation.** All of this is world space: nothing depends on the screen's shape.
- **Zoom 0.75 to 2.0.** The slide is about 40 px at zoom 1 and 80 px at zoom 2. Door frames soften
  at zoom 2 like every building (ADR 0050 §6). Look gates check zoom 0.75, 1.0 and 2.0 in both
  orientations.

### 11. Legal
Gates, arms and hoses are generic industrial parts drawn from our own in-repo models:
- a segmented roll-up shutter and a sliding-leaf door;
- a loading boom with a hose drop, like a road-tanker loading rack.

No look from Command & Conquer, Red Alert or any other game: no ore-truck dump, no conveyor
"refinery dock", no named unit's silhouette. The art rows screen their frames (ADR 0050 §8) and
STYLE.md records the look.

### 12. Tests (what is proven headless)
- **P790:**
  - the producer id is in SPAWNED from a factory, a refinery's free tanker and an airfield, and 0
    from a scenario spawn and a building;
  - no state hash or golden moves;
  - about 5 mutants.
- **P791:**
  - the slide's offset at birth is within 1 px of the door point and 0 at the end;
  - it shrinks monotonically and freezes in a pause;
  - an order mid-slide gives no jump larger than one frame's step;
  - a ring-walked unit, a NORTH or WEST factory and an unseen enemy tile get no slide;
  - `reduced` gives none; the pick follows the rig;
  - no allocation per frame.
- **P792:**
  - frames by age, hold and close; the own pre-open and its timeout; the enemy hide;
  - a site, a blackout and stage 2 hide the door; ghosts show none;
  - a pause freezes it.
- **Art rows:** the door element lies in the exit cell's column on its wall (the pins in
  `tests/art/test_fossil_buildings.gd:316` and `tests/art/test_renew_buildings.gd:312-335`,
  extended to `door_e`), the team share and KRITISK gates, and the atlas pins.
- **P800/P801:**
  - the docked rule for own and enemy tankers; the snap and its bound;
  - the arm sequence against a scripted UNLOAD of 20 and 18 ticks;
  - the release on leaving; the cargo bar rule.
- **Not headless:** the look (Michael at every look row), the phone frame time (the phone card).

## Consequences
- **Factories.** Units come out of a real door, on the walls the camera sees. The bottom-right
  seat's factories (NORTH or WEST) show nothing new, because those walls are hidden.
- **The sim is untouched** but for one event int. Replays, goldens, AI timing and kernels stay.
- **Mismatch.** For up to about one second a new tank is drawn up to 1.1 tiles behind where the
  sim says it is. Pick and bars follow the drawing; shots do not.
- **The refinery** gets a working arm. A longer, more realistic unload is a balance decision
  (question 2).
- **Upkeep.** Two more element kinds to keep (door, arm), with their atlas rows, plus the second
  door on four models.

## Alternatives considered
- **A: the unit is born at the door inside the footprint and drives a real exit path.** Realistic,
  and Commands still drive everything, but:
  - The footprint is solid for every class (`Buildings.gd:83`). `line_clear` tests the start tile
    (`FixedMath.gd:94-130`), so `_check_line` hands the unit a FIELD (`Movement.gd:210-231`) whose
    blocked start names no next tile, and the stall rule ends it idle inside. An exit needs a new
    navigation mode in INTENTS, a scripted intent.
  - A "not yet commandable" lock needs a hashed row column: `STATE_FORMAT` 9, `ROW_ARRAYS`, the
    snapshot, and a rule in `Sim._own_rows` (`Sim.gd:291`) for every unit-group Command.
  - Targeting from inside the hall would need the TARGETING kernel and its GDScript twin to skip
    the row (ADR 0013 §2). Pushes of a unit inside a footprint go through the SEPARATION kernel.
  - Queued units: two units in one doorway in successive ticks overlap inside; production would
    need a "door busy" hold (more state).
  - A door blocked from outside, by a building on the ring tile: the unit is stuck inside
    (the livelock pattern of a covered dock, Phase 4 notes).
  - Every golden, smoke seed and replay fixture moves. The AI gets its units `exit_ticks` later,
    so the balance runs must be redone.
  - About 6-8 rows and 1200-1600 production lines with C++ twins, sanitizer cases and mutation
    tests, against about 4 view rows. Rejected for cost, unless Michael wants it (question 1).
- **B0: B without the event field**, finding the producer from the spawn tile and
  `producer_row`. It fails for a refinery's free tanker and two adjacent rings. Rejected.
- **A tank silhouette drawn inside the open door before it spawns.** It needs per-type frames.
  Rejected; the pre-open of §4 gives the "something is coming" cue.
- **Fading the tank in from the dark doorway with `modulate`.** One draw call per switch in the
  y-sort (P740's probe). Rejected.
- **A jamb overlay (the door frame drawn over the emerging tank).** Kept as a conditional row
  (P797), only if Michael finds the tank's overlap of the door frame wrong at the gate.
- **A view per facing (ADR 0033 A3).** Still rejected for the page budget.

## Questions for Michael
1. **Drive-out:** B, view-only (recommended: about 4 small rows, no rule change, you can order the
   tank at once), or A, real in the rules (about 6-8 rows, the tank is yours about one second
   later, and every test baseline moves)?
2. **Unload time:** keep today's 1.3 s and fit the arm into it (recommended), or make it about
   2.5-3 s with no pay during connect and release? That costs about 3-4 % income at a 6-tile trip,
   a little more for Facet's faster tankers.
3. **Gate style:** Ironward a segmented roll-up shutter (recommended) or two swing leaves; Facet
   two slatted leaves that slide apart into the walls (recommended) or slats that rise.
4. **Unload look:** the tanker parks side-on and a swinging arm drops a hose onto its top
   (recommended: like a real loading rack, and it fits 1.3 s), or it reverses into the bay and
   couples at the back (needs the longer time of question 2 to read)?
5. **Second door on the east wall** (you said yes in ADR 0033, but it was never drawn): draw it now
   for the factories and refineries (recommended)? North and west walls stay hidden, so the bottom
   seat shows no gate.
6. **Cargo bar while docked:** show your own tanker's bar while it unloads, so you see it drain
   (recommended), or keep it only while selected as today?
