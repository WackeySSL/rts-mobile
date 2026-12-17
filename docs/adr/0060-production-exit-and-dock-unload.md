# ADR 0060: The factory gate, the real drive-out and the tanker's unload at the dock

**In short, for Michael:** when a tank is bought, the factory's gate opens, the tank is made inside
the doorway and really drives out onto the apron, and only then does it take your orders. An order
you give it meanwhile is kept and carried out the moment it is out. The gate closes behind it.
When a tanker reaches its refinery, it parks side-on in the bay, an arm swings over and lowers a
hose, the oil (or, for Facet, the brine) is pumped with a working light, then the arm lifts and the
tanker drives off. The unload keeps today's 1.3 seconds.

The drive-out changes the game's rules, so it costs more than a picture would:
- six small rule rows, two of them in the C++ fast path and its GDScript twin;
- a new save-state layout;
- every test baseline re-pinned twice;
- a new tank is yours 0.9 to 1.3 seconds later than today.

You see every look on the phone preview before it is merged.

Status: **accepted, 2026-11-29**. Michael's answers are below (relayed by the lead). Written by the
architect on branch `claude/exit-unload-plan` (base `main` at 23ad621b). Plan:
`docs/plans/2026-11-29-production-exit-and-unload.md` (parts 1 and 2: rows P791-P809 and P823).
Part 3 of the same plan (lithium for Facet) is ADR 0061.

It amends, by dated notes in P810 (the accepted texts stay):
- ADR 0018 §5 (a finished unit appears on the exit tile): it is born inside the doorway and drives
  out (§2-§4).
- ADR 0008 §4 (INTEGRATE tests only the destination tile): a leaving unit's steps inside its
  producer's footprint are not tested, and it takes no push (§3).
- ADR 0017 §2 (placement rules): no footprint may cover a building's exit or dock tile (§5).
- ADR 0013 §2 and the twin rule: the INTEGRATE and TARGETING kernels and their GDScript twins
  change in one PR each (§3, §5).
- ADR 0012 §3 (the snapshot's COPIED columns): `exit_left` and `exit_dir` (§2).
- ADR 0027 §1 ("life never moves a rig's node"): a docked tanker's rig is drawn at the bay point,
  at most 600 milli from its position (§10).
- ADR 0033 §3 (art A4, "a door on both front walls", answered yes on 2026-11-09 but never drawn):
  the factories' and refineries' second door is drawn here (§9).

## Michael's answers (2026-11-29)
1. **Drive-out: A, real in the sim** ("Real in the game"). The unit is born at the door inside the
   footprint and must drive out before it can be ordered.
2. **Unload time: keep 1.3 s.** The arm sequence fits today's UNLOAD; no `dock_ticks` (P806
   retired).
3. **Gates:** a roller shutter for Ironward, sliding slats for Facet.
4. **Unload look:** side-on, with an arm and a hose. No backing in.
5. **East doors: yes, now** (gates on both factories, bays on both refineries).
6. **Cargo bar: unchanged.** Shown only while selected (UF1). The contradicting help text,
   `data/help/how_to_play.tres:479`, is fixed to match (ADR 0061's P820).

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
  (`ProductionSpawn.gd:111-134`).
  - So a blocked exit moves the unit to the next open ring tile, and a closed ring holds
    production.
  - Units never block the ring: passability is terrain and footprints only (`World.is_passable`,
    `game/sim/World.gd:641`).
  - No sim code changes terrain during a match (`World.set_terrain` has no caller in `game/sim` or
    `game/core`), so only a footprint can close a ring tile.
- **The data.** Heavy Yard and Motor Hall: `exit = Vector2i(1, 3)` on a 3 x 3 footprint
  (`data/units/vehicle_factory.tres:18,21`, `data/units/renew_factory.tres:18,21`): the ring tile
  south of the footprint's middle column. Vehicles take at least 225 ticks to build (`build_ticks`
  of the VEHICLES tab in `data/units/`).
- **The facing.** `Buildings.facing` picks the side nearest the map centre, a pure function of the
  position (`game/sim/Buildings.gd:28-46`); `turned_at` turns the offset (`Buildings.gd:58-62`). The
  top-left seat's buildings face SOUTH or EAST, the bottom-right seat's NORTH or WEST (ADR 0033 §1).
- **The first order.** `ProductionSpawn._start`: a harvester starts in SEEK; any other unit gets a
  MOVE to its tab's rally point if one is set (`ProductionSpawn.gd:171-183`).
- **The event.** `add_unit` pushes `[SPAWNED, id, x, y, type, owner, 0, 0]`
  (`game/sim/WorldRows.gd:111-124`).
- **The footprint is solid.** `Buildings.add` makes every footprint tile cost 0 for every class
  (`Buildings.gd:83`, `:118`).
  - `FixedMath.line_clear` tests every tile the segment touches, the start tile included
    (`game/sim/FixedMath.gd:94-130`). So `_check_line` gives a unit inside a FIELD
    (`Movement.gd:210-231`) whose blocked start names no next tile, and the stall rule ends its
    order (`Movement.gd:345-352`).
  - INTEGRATE tests only the destination: a step that lands on a blocked tile is cut to its x or y
    part, else the unit stays (`game/sim/Movement.gd:319-325`, the test at `:487-498`). So a unit
    inside a footprint cannot move from one footprint point to another.
  - Speed does not depend on terrain: cost 0 blocks and every other cost moves at `type_speed`
    (`Movement.run`, `Movement.gd:114-135`).
- **Kernels.**
  - The C++ kernels are FLOW, TARGETING, SEPARATION, INTEGRATE and FOG
    (`native/sim_kernels/src/bind/kernel_*.cpp`; the gates at `FlowCache.gd:147`,
    `Targeting.gd:104`, `Separation.gd:64`, `Movement.gd:360`, `FogUpdate.gd:52`).
  - INTENTS (`Movement.run`), PRODUCTION, ECONOMY and COMMANDS are GDScript only.
  - The integrate kernel borrows the row columns it writes, `nav_mode` among them
    (`native/sim_kernels/src/bind/kernel_integrate.cpp:100`).
  - The sanitizer harness has cases per kernel (`native/sim_kernels/sanitizer/integrate_cases.cpp`,
    `targeting_cases.cpp`) and knows the state formats (`native/sim_kernels/sanitizer/dump.h:33`,
    `KNOWN_FORMATS` 1-8).
  - Lockstep tests compare twin and kernel (`tests/sim/native/`).
- **State.** `World.STATE_FORMAT` is 8 (`game/sim/World.gd:80`). `ROW_ARRAYS` are the hashed row
  columns (`game/sim/WorldShape.gd:14-42`).
- **Golden exceptions.**
  - Exception 10 (`docs/plans/2026-10-11-phase-2.md:482-495`) re-pins a change of the hash's
    layout: `golden_hex`, `TICK_0_SEED_1`, the `STATE_FORMAT` pin and `KNOWN_FORMATS`.
  - Exception 3 covers a moved arena run.
  - Exception 30 is the last numbered one on `main`. ADR 0061's P812 takes 31; this ADR takes
    **32** (§7).

### How the factories are drawn today
- **Ironward's Heavy Yard (`vehicle_factory`)** is the 3D-baked faction's building, but the game
  still ships its artgen SVG frames: `assets/art/iso/fossil/bld/vehicle_factory_{hull,dmg2,shadow}.svg`
  and `vehicle_factory_sheet.tres` (parts `hull`, `dmg2`, `shadow`; no `anim`).
  - The bake tool and Michael's approved look are on `main` (P644b, #774; P644c, #789).
  - The PNG atlas path (P644a2, branch `claude/p644a2-png-atlas`) is not merged, so no building PNG
    and no `owned.tres` ship yet.
- Its door is one ArtModel box on the +y wall: `"box hull iron 0 0.86 0.06 1.1 0.02 0.72"`
  (`assets/art/models/fossil/vehicle_factory.tres:24`), under the team lintel, hazard stripes before
  it.
- **Facet's Motor Hall (`renew_factory`)** is SVG (artgen) and stays SVG: its tall graphite door
  with titanium slats is at `assets/art/models/renew/renew_factory.tres:40-44`. Its sheet has no
  `anim` part either.
- **The `anim` element** (P144, P644c): a building may have one `anim` part, with frames named
  `_f<K>`, which the view plays as a **loop** (`game/view/BuildingLayer.gd:29-34`, `:554-575`,
  `:758-790`; `BuildingAnims.frame_at`, `game/view/BuildingAnims.gd:30-32`).
  - The bake writes `<id>_anim_f<N>.png` from the ArtModel's `frame_prims(&"anim", f)`
    (`tools/prerender/BakeBuilding.gd:20-43`, `tools/prerender/bake_model.gd:175-192`).
  - Detail parts do not follow its poses (ADR 0053's P644c note).
  - A gate is not a loop.
- **Doors on one wall only** (`assets/art/STYLE.md:1391-1398`, `:1481-1487`): ADR 0033's A4 row
  P195c-2 never merged.
- **The exit puff.** `GroundFx._exit_puffs` lays a dust puff at the SPAWNED point
  (`game/view/GroundFx.gd:242-268`).
- **The rig.** A unit's rig stands at `prev + (cur - prev) * alpha` (`game/view/UnitLayer.gd:775-783`).
  - A new row's `prev` is its own position (`game/core/MatchSnapshot.gd:749-751`).
  - A building sorts at its footprint centre (`BuildingLayer.gd:3-6`): a unit south or east of the
    centre draws in front of it, one north or west behind it.

### How a tanker unloads today
- **The loop.** `Harvest.run` (`game/sim/Harvest.gd:51-153`):
  - RETURN gives the order to the dock. An ended order within `dock_reach_milli` (1500,
    `data/rules.tres:30`) of the dock turns to UNLOAD (`Harvest.gd:115-135`).
  - UNLOAD pays `credits_per_ore` (25) every `unload_ticks_per_ore` (1) ticks (`Harvest.gd:136-146`,
    `data/rules.tres:26,28`). Empty, the tanker goes back to SEEK with the order in the same step.
- **The time:** an Ironward tanker (capacity 500) unloads for **20 ticks (1.33 s)**, a Facet one
  (450) for **18 ticks (1.2 s)**, after one tick of RETURN at the dock.
- **The dock:** `dock = Vector2i(1, 3)` turned to the facing (`data/units/refinery.tres:19,22`,
  `renew_refinery.tres:19,22`; `Harvest._dock`, `Harvest.gd:344-353`). The tanker stops within one
  step of its goal (`Movement.gd:325-328`).
- **The cargo bar (UF1):** own tanker, while selected only (`game/view/TankerCargo.gd:13-21`).
- **The Oil Works** (`refinery`): an open dock hopper on the front wall
  (`assets/art/models/fossil/refinery.tres:21-31`), with `steam` and `flame` emitters and no
  `anim`.
- **The Fuel Works** (`renew_refinery`): a dark dock mouth and two `steam` emitters
  (`renew_refinery.tres:66-68`). ADR 0061 restyles it as the Salt Hall.
- **Own state.** `harvest_mode`, `home` and `order` are own-only for the AI
  (`game/sim/PlayerView.gd:18-22`, `:57`). Enemy life may only use what the player sees
  (ADR 0027 §6).

## Decision

### 1. The drive-out is real (option A)
- A vehicle from a factory with a door is born inside the doorway and drives out in the sim.
- It is not orderable until it is out. Orders given meanwhile are kept and carried out when it
  leaves (§4).
- Everything is integer and deterministic, with every number in data.
- Squads (barracks), aircraft (pads) and a refinery's free tanker are unchanged: their producers
  have no door depth (§2).

### 2. State and data
- **Two hashed row columns** (`ROW_ARRAYS`, so `STATE_FORMAT` + 1 (9, or 10 if ADR 0056's P701 takes 9 first), `KNOWN_FORMATS` gains it; copied
  into the snapshot for the view):
  - `exit_left`:
    - on a **unit** row, the drive-out steps left, 0 for a free unit;
    - on a **producer** row, the gate ticks left before the waiting unit is born, 0 for a shut door.
  - `exit_dir`: the leaving unit's direction, a `Buildings.Facing` (0-3), meaningful only while
    `exit_left > 0`.
- **Data (rule 5):**
  - `BuildingDef.door_depth_milli`: how far behind the exit tile's centre the door plane lies.
    - Heavy Yard 1140, measured from the model's door at y 0.86 (`vehicle_factory.tres:24`).
    - Motor Hall 1000 (the door at 0.955-0.99, `renew_factory.tres:40-41`).
    - Every other building 0 (no drive-out).
    - `tests/art` pins each model's door plane to its data value.
  - `BuildingDef.door_depth_e_milli` (row P809s): the same depth for a producer facing EAST or
    WEST, whose door is the `door_e` in the +x wall; 0 means use the south depth.
    - Heavy Yard 900, Motor Hall 650 (their east gates, P809a and P809b).
    - NORTH and SOUTH keep `door_depth_milli`.
  - `rules.tres`: `exit_wait_ticks = 4` (the gate opens, 267 ms) and `exit_max_ticks = 30` (a
    bound: a data test refuses a building and unit pair whose drive needs more).

### 3. The drive-out, tick by tick
1. **The gate.**
   - PRODUCTION finds a done head whose producer has a door depth, whose turned exit tile is
     passable for the unit's class, and whose holds pass (§5).
   - It sets the producer's `exit_left` to `exit_wait_ticks` and keeps the item at 100 %.
   - The producer's `exit_left` counts down once per PRODUCTION.
2. **The birth.** When it reaches 0, `ProductionSpawn` adds the unit at the exit tile's centre
   minus `n x type_speed` along the facing:
   - `n = ceil(door_depth_milli / type_speed)`;
   - so it is born at the door plane, up to one step deeper, and n whole steps land it exactly on
     the exit tile's centre;
   - its `exit_left = n`, its `exit_dir` the facing, its first order (rally MOVE, or SEEK) set as
     today (`_start`).
3. **The steps** (`Movement.run`, INTENTS, GDScript only). A row with `exit_left > 0`:
   - gets the intent `exit_dir x type_speed`;
   - gets no line check, no field and no stall;
   - has `exit_left` decremented by 1.
4. **INTEGRATE** (kernel and twin). A row whose `exit_left` is still above 0 after that decrement
   (every step but the last):
   - moves by its intent alone, with no push and no destination test;
   - gets no arrival and no field upkeep.

   The last step runs under today's rules: it lands on the passable exit tile.
5. **Release.** From the next tick the unit is an ordinary row. Its kept order runs (§4).

- **Totals:**

  | Unit | Speed | n | Ticks from done to orderable | Today |
  | --- | --- | --- | --- | --- |
  | Ironward heavy tank (Heavy Yard) | 73 | 16 | 4 + 16 = 20 (1.33 s) | 0 |
  | Ironward Flarejack | 120 | 10 | 14 (0.93 s) | 0 |
  | Facet tank (Motor Hall) | 93 | 11 | 15 (1.0 s) | 0 |
  | Facet scout | 147 | 7 | 11 (0.73 s) | 0 |

- **Hidden walls.** A NORTH- or WEST-facing factory's unit is born north or west of the centre, so
  it sorts behind the building and emerges from behind it, which is the right occlusion. Its gate
  is on a hidden wall and is not drawn.

### 4. Commands to a leaving unit are deferred, not rejected
- **Commands are applied as today.** Their validation and per-type rules write `order`, `goal`,
  `target`, `stance` and `harvest_mode` on the row, and `Movement.reset_nav` resets its navigation
  as for any unit.
- **Nothing acts on that order until release:**
  - `Movement.run` (§3) skips the row's navigation;
  - TARGETING skips it as a shooter (§5);
  - the ECONOMY steps that act on a row's own position skip rows with `exit_left > 0`:
    `Carry.board`/`Carry.run` (board, unload), `Mines.lay` and `Repair.run`'s repair of the row.
- **On release** the last order given runs from the exit tile. STOP leaves it standing there; a
  rally MOVE goes to the rally point; a harvester goes to SEEK.
- No new pending-order state is needed: the order columns are the queue of one.
- **What players and the AI see:**
  - The input layer is unchanged: tap, box select and double-tap select a leaving unit like any
    other, and an order to it is accepted.
  - `docs/HOW_TO_PLAY.md` gets a row: "a new vehicle rolls out of its gate first; an order you
    give it meanwhile waits until it is out".
  - The AI is unchanged too: its Commands to a leaving unit wait the same way. It gets each vehicle
    0.7-1.3 s later than today, so its waves form a little later. Its baselines move (§7).
  - Replays and resume repeat it exactly: it is state plus Commands.
- **Rejected instead:** dropping such Commands. That makes a tap-and-order on a new tank silently
  fail, and the AI would need to re-send.

### 5. Blocking, queues and combat
- **The door's exit tile is closed** (a footprint over it, the only way on today's code; P195c-1's
  livelock note): no gate and no drive-out. The unit is placed by today's ring walk on the next
  open ring tile, with `exit_left` 0. A closed ring holds production as today.
- **No new building may close it.** Placement answers OCCUPIED for a footprint that covers any
  building's turned exit or dock tile (any owner). The ghost turns red as over a unit; no new
  reason or glyph. This also ends the dock-tile livelock of the Phase 4 notes. The AI asks the
  same `Placement.reason` through `PlayerView.placement`, so it follows by itself.
- **A unit stands in the way** on the apron or the exit tile:
  - units are not obstacles to passability;
  - the leaving unit takes no push and keeps driving;
  - the others are pushed aside by separation as today (their half of the pair push);
  - the two may overlap for a few ticks.
- **Another unit is leaving** (a queue of finished units): PRODUCTION holds the next done head
  while the producer's `exit_left > 0`, or while a row with `exit_left > 0` stands inside the
  producer's footprint. It is a scan of the rows only while a head waits: event cadence, at most
  `max_rows`.
  - A queue of finished units therefore leaves one per gate cycle (11-20 ticks).
  - Vehicles take at least 225 ticks to build, so a normal queue never notices. A queue whose next
    item is already done (a long low-power wait) waits at most one cycle.
- **Combat.**
  - A leaving unit can be seen, targeted and hit (it stays a TARGETING candidate, and projectiles
    and hitscan use its position).
  - It does not acquire or fire: the TARGETING kernel and its twin skip rows with
    `exit_left > 0` as shooters, with no target, no ATTACK lock, no HOLD or CHASE navigation
    writes.
  - It may die inside the doorway; Removal is unchanged.
  - The producer's door timer sits in the same column: a producer has speed 0 and no weapon, so
    the kernels' rules change nothing for it.
- **The producer dies or is sold while a unit leaves:** its footprint opens (`Buildings`' cost
  write); the unit finishes its steps.
- **Low power or a blackout:** production already waits, and a unit already leaving finishes.
- **Fog:** a leaving unit sees and is seen from its position, as any row.

Note (2026-11-30, P851, ADR 0063 §4 and §6; the text above stays as accepted): "No new building
may close it" covers a deploy footprint too. An HQ vehicle's set-up is refused (OCCUPIED) over any
building's turned exit or dock tile, any owner, because the deploy form runs inside
`Placement.reason`; `Placement.known_reason` tests the exit and dock tiles of the buildings the
player knows. Rows P853 and P854.

Note (2026-12-04, P697e; the text above stays as accepted): a blocked dock falls back to the first
passable ring tile. When the refinery's own turned dock tile cannot be entered by the harvester's
move class (water, scrub, or an older building's footprint, which "no new building may close it"
does not cover), RETURN's order and its `dock_reach_milli` test both use the first passable tile of
the footprint's ring walked from the dock (`ProductionSpawn.tile_from`, the free harvester's walk,
the same transpose rule). An open dock is unchanged, and a ring with no passable tile keeps the dock.

### 6. What the view does
- **The rig is drawn at the unit's real, interpolated position.** No slide and no offset; pick,
  ring and bars are as for any unit.
- Born at the door plane, south or east of the footprint centre on the drawn walls, it sorts in
  front of the hull: the tank rolls out of the open doorway.
- The exit puff (`GroundFx`, at the SPAWNED point) now rises in the doorway as it starts to roll.
- **Door elements** (§8) follow the sim: a producer's `exit_left > 0` plays the opening frames
  (frame by its remaining ticks and `alpha`).
  - The gate holds open while a row with `exit_left > 0` is inside the footprint, then closes over
    `door_close_ms`.
  - Own and enemy factories are drawn alike, because it is public state. An enemy's gate moves
    only on a seen tile.

### 7. Tests, mutants and re-pins
- **Exception 32 (new, this plan; the way P812 names 31).** The drive-out rows re-pin, with a note
  in the PR that says why:
  - every state-hash pin outside exception 10's list: `bases_golden_hex` and `air_golden_hex` in
    `data/dev/perf_gate.tres`, `GOLDEN_HASH` and `GOLDEN_TICKS` in
    `tests/ui/tutorial/test_guide_view_only.gd`, the smoke-run pins, and the replay and resume
    fixtures that pin a hash;
  - the AI baselines: the balance harness's baseline set (`scripts/ci/balance-plan.sh`), re-run in
    GitHub Actions only.
  - Exception 3's arena pins do not move: `perf_arena` has no producer. If they move, the row stops
    and asks.
- **P791 (columns, the next format):** exception 10 (its four pins) plus exception 32 (the layout moves
  every state hash once).
- **P796 (turned on):** exception 32 again, for the trajectories.
- **Mutants per sim row** (CLAUDE.md, at most about 10 chosen):
  - P791: about 3. A column missing from `ROW_ARRAYS`, the snapshot not copying it, a non-zero
    default.
  - P792: about 8.
    - The wait counted off by one.
    - The hold ignoring a leaving unit, or ignoring the producer's timer.
    - The birth depth not rounded to `n x speed`.
    - `exit_dir` not turned.
    - The closed-door fallback skipped.
    - `Carry` or `Mines.lay` not skipping a leaving row.
  - P793: about 8, in the GDScript twin and the kernel alike.
    - The destination test or the push not skipped.
    - The arrival not skipped.
    - The decrement missing or doubled.
    - The last step skipped as well.
    - The intent's sign.
  - P794: about 4. The shooter skip removed; the skip also removing it as a target; HOLD or CHASE
    writes kept.
  - P795: about 4. The exit tile not turned; the dock tile ignored; own buildings only.
  - P796: about 2, on the data: the depth 0; the wait 0.
- **Determinism:**
  - two runs give the same hash;
  - the lockstep twin against the kernel (`tests/sim/native/`) on scripted drive-outs;
  - the sanitizer harness's new integrate and targeting cases (CI only);
  - a seat-swap pair (`*_mirrored` scenarios) gives mirrored drive-outs.
- **Not headless:** the look (Michael), the phone frame time (the phone card), the AI's balance
  (GitHub Actions).

### 8. Door elements: a one-shot part beside the `anim` loop
- **Parts.** New sheet parts `door` (the +y wall's door) and `door_e` (the +x wall's), short frame
  sets cropped to the door, `_f<K>` frames like `anim`.
  - Frame 0 is the first opening step: the hull keeps drawing the shut door. The element is hidden
    at rest.
  - The refinery's arm is the one exception: its folded arm is frame 0 and always shown (§10).
- **The view.**
  - A `BuildingDoors` helper beside `BuildingAnims` gives a door building one `Door` child.
  - The sequence is open, hold, close. The open is driven by the producer's `exit_left` (§6) or the
    dock (§10). The hold lasts while a unit leaves or is docked.
  - `door_close_ms` and `door_hold_max_ms` are in `data/life_settings.tres`.
  - One region write per frame change.
- **Rules it shares with `anim`:** a site, a blackout and damage stage 2 (ADR 0028 §3) hide the
  `Door`; ghosts show none. Reduced effects keeps doors (`BuildingLayer.gd:34`).
- **Looks (answer 3):**
  - **Ironward:** a segmented roller shutter that rolls up into the drum under the team lintel,
    over a lit interior strip.
  - **Facet:** the titanium slats slide apart into the walls as two leaves, a mint guide strip
    inside.
- **Pipelines:**
  - Facet: artgen SVG from ArtModel poses (`anim`'s grammar, `"door N"`,
    `"door f group shift|turn ..."`).
  - Ironward: the same ArtModel gives SVG frames now. The bake gives `<id>_door_f<N>.png` once the
    PNG path ships (P644a2). The bake's `anim` path widens to door parts, and detail parts with a
    door `group` follow its poses.
  - All our own models (ADR 0046).

### 9. The second door (ADR 0033 A4, answer 5)
- **Factories:** the Heavy Yard and the Motor Hall get a gate on the +x wall at the EAST exit cell,
  (3, 1) turned (ADR 0033 §1's table).
- **Refineries:** the Oil Works and the Salt Hall (ADR 0061) get a second bay there.
- The view picks `door` for SOUTH and `door_e` for EAST. NORTH and WEST stay hidden walls; their
  units emerge from behind the building (§3).

### 10. The dock (view) and the unload sequence (answers 2, 4, 6)
- **Docked:**
  - an own tanker in `harvest_mode` UNLOAD with `home` naming the refinery;
  - any other tanker only on public facts: still (`prev == cur`) within `dock_view_milli` of the
    bay point of a refinery of its own owner.
- **The bay point** is a `dock` emitter in the ArtModel, carried into the sheet by artgen, turned
  to the facing.
- **While docked:**
  - the rig is drawn at the bay point (an offset of at most `dock_view_milli`, blended over
    `dock_settle_ms`), its hull side-on to the wall under the arm;
  - when it leaves, the offset blends out;
  - pick and bars follow the rig.
  - **This is the one bounded case where life moves a rig's node** (amends ADR 0027 §1): at most
    600 milli, only while docked.
  - Reduced effects: no snap and no turn.
- **The cargo bar is unchanged** (UF1, answer 6).
- **The sequence inside today's 20 (Ironward) or 18 (Facet) UNLOAD ticks:**

  | Step | Time | Frames |
  | --- | --- | --- |
  | Swing the arm out | 4 ticks, 267 ms | folded → over the tank top, 2 frames |
  | Connect | 1 frame | hose down, coupling lit |
  | Pump | the rest, about 13-15 ticks | 2 frames alternating on `pump_frame_ms`: the pump lamp and a pulse in the hose |
  | Release | from the tick the tanker leaves, `door_close_ms` | the arm lifts as it rolls away |

- **Ironward:** an iron boom with a hose drop on the Oil Works' dock roof. The flare burns brighter
  while pumping (§11).
- **Facet:** a white ceramic arm with a pale brine hose. The near evaporation pan's brine level
  shimmers in the pump frames, and vapour rises from the pans (§11). No oil is shown for Facet.

### 11. With ADR 0059 (realistic FX, accepted, on `claude/fx-plan`)
- **Clock.** The view's timings run on `LifeClock` match time (ADR 0059 §1). The gate's opening
  follows the sim's ticks.
- **Draw calls: none added.**
  - Door and arm frames are regions of the sorted page, with no material and no modulate (the P740
    probe: a modulate switch in the y-sort costs a call).
  - ADR 0059's 20 / 21 / 27 stay.
- **The exit puff stays `GroundFx`'s** (outside ADR 0059's scope).
- **Pumping effects reuse ADR 0059's hosts:**
  - the Oil Works' `flame` emitter intensity (after P771);
  - the Salt Hall's `steam` on the steam flipbook (after P764);
  - P804 adds a per-building rate to `AirFx`, merged after both.
- **Reduced** removes the dock snap and the pumping boost.

### 12. Budgets
- **Sim per tick:**
  - two more row columns (8 bytes a row in the hash and the snapshot);
  - one compare per row in INTENTS, INTEGRATE and TARGETING;
  - the hold scan only while a done head waits;
  - no allocation, nothing measurable at 150 units.
- **Atlas:**
  - Door and arm frames, four elements of 3-5 frames per faction, estimated at +60 to +160 rows on
    the cross-faction page (P279's two 8-frame loops cost +46 to +67,
    `tests/view/test_iso_atlas_budget.gd:76-80`).
  - `main` pins `TODAY_CROSS` at 2768 against 3584 (`test_iso_atlas_budget.gd:146`), but ADR 0059
    finds about 48 rows left with PR #790's relief band. So the art rows depend on P742 unless
    their measurement shows room.
- **View per frame:**
  - doors: one compare per door building;
  - docks: tanker rows times a cached list of bay points;
  - no allocation.

### 13. Landscape, portrait, zoom, legal
- **Orientation:** world space only; nothing depends on the screen's shape.
- **Zoom:** at zoom 1 the drive-out covers about 40 px, at zoom 2 about 80. The frames soften at
  zoom 2 like every building (ADR 0050 §6). The gates check zoom 0.75, 1.0 and 2.0 in both
  orientations.
- **Legal:**
  - a roller shutter, sliding slats and a loading boom with a hose are generic industrial parts;
  - our own models only;
  - no ore-truck dump, no conveyor refinery dock, no other game's look;
  - the art rows screen their frames (ADR 0050 §8).

## Consequences
- A new vehicle really comes out of its building on every side, in the sim. Replays, the AI and
  multiplayer all see the same thing.
- On the two walls the camera sees, the gate opens and closes. On the hidden walls the vehicle
  emerges from behind the building.
- A new vehicle is yours 0.7-1.3 s later than today, and it cannot shoot from the doorway. An order
  given meanwhile waits.
- **Cost:**
  - six sim rows of about 60-280 production lines each, about 760 in all, about 200 of them C++;
  - two kernel twins, a `STATE_FORMAT` bump, a placement rule, exception 32;
  - every golden re-pinned twice;
  - a fresh AI baseline;
  - the view's door rows on top. Option B would have been about 4 rows and about 450 lines, with
    no golden moved.
- **Upkeep:** two element kinds (door, arm), their atlas rows, and the second door on four models.

## Alternatives considered
- **B: view-only** (the sim spawns on the exit tile, the view slides the sprite). Cheaper and
  rule-free, but Michael wants the drive-out real in the game (answer 1).
- **Rejecting Commands to a leaving unit:** a tap-and-order on a new tank would silently fail, and
  the AI would need to re-send. Rejected (§4).
- **A pending-order column** (deferral in new state): the existing order columns already hold one
  order. Rejected.
- **A new navigation mode instead of the column:** `nav_mode` is rewritten by `reset_nav`, Harvest
  and TARGETING's HOLD and CHASE, so it cannot carry "leaving" safely. Rejected.
- **Storing the exit point:** the facing and the depth rounded to whole steps make it derivable.
  Rejected.
- **Skipping the destination test for the whole drive:** a drive could end on a closed tile.
  Rejected: the last step is tested, and §5's placement rule keeps the tile open.
- **A view per facing (ADR 0033 A3):** rejected for the page budget.
- **A jamb overlay** (the door frame drawn over the emerging tank): a conditional row (P823), only
  if Michael finds the overlap wrong at the gate.

## Questions for Michael
All answered on 2026-11-29 (above). The look gates remain.

## Amendment (2026-12-16, row 240): no hidden wall for the infantry halls
ADR 0033's amendment of the same date moves the exit of a type with `exit_front_walls` (the
Bunkhouse and the Crew Hall) off the hidden walls: NORTH uses EAST and WEST uses SOUTH
(`Buildings.exit_facing`). So "Hidden walls" (§3) and §9 no longer apply to the halls: their squads
always leave on a wall the camera sees. The halls also get a door depth, 600 milli-tiles on every
wall (`door_depth_milli`; no `door_depth_e_milli`), so a squad is born just inside the wall, behind
the hall in draw order, and steps out through §3's gate and walk (the 4-tick wait, then
ceil(600 / speed) steps: 9 for a rifle squad, 10 for a rocket squad, about 0.9 s from done to
orderable), the same for every seat. The halls have no door art, so the view draws no opening;
`BuildingDoors.part_for` is unchanged. Vehicle factories and refineries keep §3's hidden walls.
