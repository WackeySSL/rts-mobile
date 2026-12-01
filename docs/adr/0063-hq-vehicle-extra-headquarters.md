# ADR 0063: The HQ vehicle and extra Headquarters

**In short, for Michael:** each side gets one new vehicle, built at the vehicle factory once you
have the radar. You select it, tap DEPLOY, and drag a ghost of the Headquarters to a free spot (the
ghost starts on the vehicle, so a second tap on the check mark deploys it where it stands). The
vehicle drives there, braces and unfolds for about 3 seconds, and becomes an extra Rigworks or
Grid Hub. Each Headquarters lets you build around it, makes power, and keeps your structures
coming if the first one falls. While you own a living HQ vehicle you have not lost. You chose one
vehicle at a time and no cap on Headquarters, and the names Spudder (Ironward) and Hubcar (Facet).
You see the looks as screenshots and on the phone preview before they are merged.

Status: **accepted, 2026-11-30** (Michael; his answers are below, relayed by the lead). Written by
the architect in row P850 on branch `claude/plan-hq-vehicle` (base `main` at d44c07ca) and
accepted in row P851. Plan: `docs/plans/2026-11-30-hq-vehicle.md` (rows P850-P868).

**Number.** 0058 (splash intro, `claude/s17-intro-video-plan`), 0060 and 0061 (factory exit and
fields, `claude/exit-unload-plan`) and 0062 (radar and satellite, V2a) are taken on other branches;
the lead assigned this ADR 0063, rows P850-P868 and exception 34 (2026-11-30).

**Michael's decision** (2026-11-30, relayed by the lead): "A vehicle that builds a new
Headquarters elsewhere. It is built at the vehicle factory, drives out, and deploys into an extra
HQ: Ironward's Rigworks or Facet's Grid Hub, 3x3. More than one HQ is allowed, and each new one
extends the build reach."

## Michael's answers (2026-11-30)
Verbatim, relayed by the lead: "Ja til anbefalingerne" (yes to the recommendations), so every
question at the end is answered with its recommendation:
1. **Names: Spudder** (Ironward) and **Hubcar** (Facet). Screened on 2026-11-30 from the
   architect's knowledge only, with no web or trademark search (§10's screening note); Phase 7's
   trademark screening is the final check, as for every earlier name.
2. **Limit: B**, one HQ vehicle at a time per player (queued ones count), no cap on Headquarters.
3. **Victory: A**, a living HQ vehicle keeps its player in the match.
4. **Fold-out: A**, the vehicle braces (3 frames), then the HQ rises behind dust.
5. **Spot: A**, the deploy aim: drag the ghost, which starts on the vehicle.
6. **AI: A**, it copes with extra HQs and the vehicle, and Normal and Hard rebuild a lost HQ.
7. **Numbers: yes**, the starting values of §1, and the HQ takes the vehicle's share of health.
8. **Look gates: yes**, screenshots per art row and the fold-out on the phone preview before merge.

**Supersedes in part** (dated notes placed in P851, 2026-11-30; no accepted line is rewritten):
- **ADR 0023 §8**, the row "A mobile base that unfolds into an HQ: dropped (C&C's MCV)"; **§13**,
  the rows "Forge, Forge Rig", "Nexus, Nexus Carrier" (their "no mobile base" decision only; the
  names stay rejected) and "Mobile base unfolding into the HQ"; and **decisions row 15**'s "no
  mobile base". Michael's decision lets the mechanic in. The look stays original (§9) and the names
  are new (§10).
- **`svg-art-style` skill, "Originality"**: the item "a mobile base that unfolds into a
  headquarters" is replaced by the look rules of §9 (exact wording in the plan, edited by the lead).

**Amends** (dated notes placed in P851, 2026-11-30):
- ADR 0007 §5: `Command` type 21 is DEPLOY; 19 stays PATROL's (ADR 0037), 22-29 stay reserved.
  §1: the next `STATE_FORMAT`.
- ADR 0017 §2: Placement gains a deploy form (§4) and a known-map form (§6).
- ADR 0018 §7: the defeat rule (§7 here).
- ADR 0012 §3: the snapshot copies `deploy_cell`.
- ADR 0060 (P795): its exit and dock rule applies to a deploy footprint too.

## Context
Facts on `main` at d44c07ca unless a branch is named.
- **Headquarters.** `data/units/headquarters.tres` (Rigworks) and `renew_hq.tres` (Grid Hub): 3x3,
  2,000 hp, armour Building, +20 power, sight 7,000, `produces` STRUCTURES, no cost, no build time
  and no tab: nobody can queue one. A match starts with one (GDD "Match setup").
- **Build reach.** `Placement._reach_and_cap`: a footprint must lie within `build_reach_tiles` (4,
  `data/rules.tres`) of **any** own building, so every building already extends the reach; an
  extra HQ does as soon as it stands. `building_cap` 40.
- **Placement order** (`Placement.reason`): OUTSIDE, GROUND (the move cost, so other buildings
  too, and ramps), OCCUPIED (any mobile row's disc of any owner, aircraft included), then TOO_FAR
  and CAP. ADR 0060's P795 (`claude/exit-unload-plan`, accepted, not merged) adds OCCUPIED over any
  building's turned exit or dock tile.
- **One structures queue per player** (`player * TABS + tab`). Its producer is the lowest-id
  complete HQ (`Production.producer_row`); a blacked-out primary stalls the queue (ADR 0018 §5).
  So an extra HQ adds no second queue, only reach, power, sight and a spare producer.
- **Defeat** (`game/sim/Outcome.gd`, ADR 0018 §7): a player whose `had_producer` is 1 is defeated
  in PRODUCTION when they own no **complete** building whose type produces a tab (HQ, barracks,
  factory, airfield, engineering centre). A site keeps nobody alive (ADR 0026 §4). GDD line 34:
  "Victory: the enemy has neither a Headquarters nor a production building left."
- **Order modes on a unit.** `carry_mode` 1 is UNLOAD, 2 LAYING, 3 SWEEPING (`Carry.gd`,
  `Mines.gd`); every order-giving Command zeroes it (`Carry.release`). `Mines.lay` is the "go to a
  point, then act, then check again" pattern in ECONOMY.
- **Removal marks** in `build_left`: -1 CANCELLED, -2 `Carry.BOARDED`, -3 SOLD; ADR 0056 adds -4
  EXTRACTED and -5 CLAIMED (DIED flags 4 and 5). `Outcome.count_losses` skips marked rows.
- **Commands** 1-18 and 20 exist; 19 is reserved for PATROL (ADR 0037 §2's table); 21-29 free.
  Encoding is generic (header, ids, payload): a new type needs no replay change (`Replay.FORMAT`
  4).
- **Formats and exceptions.** `STATE_FORMAT` 8 on `main` (`World.gd:80`), `KNOWN_FORMATS` 1-8
  (`native/sim_kernels/sanitizer/dump.h:33`). ADR 0056's P701 takes 9; ADR 0060's P791 the next.
  Exception 30 is the last on `main`; 31 and 32 are the exit plan's; 33 is the radar plan's; **34 is claimed here**. Event
  kinds 1-8 on `main`, 9 (`ITEM`) is ADR 0056's. No new `World.Stat` (it moves `STAT_COUNT` in the
  kernels' `world_access.h`).
- **Types and hashes.** Types come from the spawns, the scenario roster, then each listed faction's
  roster by player (`WorldLoad`). A new type in a roster moves `defs_hash` (type tables, display
  names) and the type index of every later type, so state hashes of matches that load
  `data/factions/*.tres` move. The perf and base arenas load frozen defs (`data/dev/arena/`, P171).
- **Earlier decision.** ADR 0023 dropped "a mobile base that unfolds into an HQ" as C&C's MCV, and
  `svg-art-style` bans it as a recognizable design. Michael has now chosen the mechanic.
- **Merged since d44c07ca** (checked on acceptance, 2026-11-30, at d9a3db132; the facts above stay
  as written): P795 (#812, exit and dock tiles in `Placement.reason`), P791 (#817, `exit_left`,
  `STATE_FORMAT` 9), P701a (#824, `STATE_FORMAT` 10, `KNOWN_FORMATS` 1-10) and P792 (#826, the
  exit spawn). So P852 takes `STATE_FORMAT` 11 unless another row lands first, P853 adds the exit
  and dock test to `known_reason`, and P854 adds the `exit_left` check (§2). Events are still 1-8.

## Decision

### 1. The unit, one per side (all numbers in `data/units/*.tres`)
New `UnitDef` fields (default 0 or null: every other type is unchanged):
- `deploys_to: BuildingDef`: the building it becomes (World table `type_deploys_to`, -1 = none);
- `deploy_ticks: int`: the set-up time (`type_deploy_ticks`);
- `owned_max: int`: how many a player may own, queued ones counted (`type_owned_max`, 0 = no
  limit); 1 for both vehicles (answer 2 B).

Starting values for the balance run (Michael's answer 7; the harness tunes them; the GDD table
gets the row):

| Field | Ironward (`fossil_hq_vehicle`) | Facet (`renew_hq_vehicle`) |
| --- | --- | --- |
| Display name | Spudder (answer 1, §10) | Hubcar (answer 1, §10) |
| `cost` / `build_ticks` | 2,500 / 600 (40 s) | 2,500 / 600 (40 s) |
| `tab` / producer | Vehicles / Heavy Yard | Vehicles / Motor Hall |
| `requires` | `fossil_radar` (Signal Mast) | `renew_radar` (Relay Post) |
| `max_hp` / `armour` | 1,500 / Heavy | 1,100 / Heavy |
| `move_class` / `speed` | Tracked / 47 (0.7 tiles/s) | Wheeled / 67 (1.0 tiles/s) |
| `radius` / `selection_radius` / `formation_spacing` | 500 / 750 / 1,600 | 450 / 700 / 1,500 |
| `sight_range` / weapon | 6,000 / none | 7,000 / none |
| `deploys_to` / `deploy_ticks` | `headquarters` / 45 (3.0 s) | `renew_hq` / 36 (2.4 s) |
| `owned_max` | 1 (answer 2 B) | 1 |

Why these: the price sits above a Heavy Yard (1,800) because a second base is the largest single
gain; the radar requirement makes it a mid-game choice and leaves the opening and the AI's build
orders as they are; heavy and slow for Ironward, lighter and faster for Facet (GDD's faction
character); unarmed, so it needs an escort. Both types are appended at the **end** of their
faction's roster, so no existing type index moves within that roster.

### 2. DEPLOY, Command type 21
`Command.deploy(player_id, unit_id, target_x, target_y)`: one id in `unit_ids`, the point in
milli-tiles whose tile is the footprint's top-left tile (as PLACE), `target_id` 0, empty payload.
Applied in COMMANDS (the `_playing` gate, like every Phase 3 type). Valid when:
- exactly one id, an own living complete mobile row whose type has `type_deploys_to` >= 0;
- the row is not setting up (§3) and, once ADR 0060's P791 is in, not leaving its factory
  (`exit_left` 0; whichever row merges second adds the check);
- the footprint of the target type lies wholly on the map (OUTSIDE).

Nothing else is checked here: occupancy and ground are judged when the vehicle arrives (§3), so a
dropped DEPLOY can never tell the player about a unit or building under the fog. Effect: the
row gets a MOVE to the footprint's centre (`Formation.assign` with one row), `carry_mode` =
`Deploy.DEPLOYING` (4), `deploy_cell` = origin cell + 1, `ready_tick` 0. A later order-giving
Command before the set-up cancels it the usual way (`Carry.release` zeroes `carry_mode` and, for
this mode, `deploy_cell`).

### 3. Arrival and set-up (`Deploy.run`, ECONOMY after `Mines.lay`)
Rows ascending, one compare per row (`carry_mode` == DEPLOYING), no allocation. For a row that has
stopped (order IDLE) with `ready_tick` 0:
1. Its centre must lie inside the footprint rectangle (else refused, reason NOT_THERE: it was
   blocked on the way).
2. `Placement.reason(..., deployer_row = row)` must be OK (§4), and the target type's
   `building_cap` too.
3. OK: the **set-up** starts. `ready_tick` = stamp + `type_deploy_ticks`, and the footprint is
   **reserved**: `Buildings.block` (the part of `Buildings.add` that writes cost 0 for every ground
   class, clears mines, bumps `map_version`, invalidates the flow cache and re-picks ATTACK goals).
   Nobody can drive in or build on it from now on, so the swap cannot fail.
4. Refused: `carry_mode` and `deploy_cell` back to 0, the vehicle stays where it stopped, and
   event `DEPLOY_REFUSED` (11: `[11, row id, reason, origin col, origin line, owner, 0, 0]`).

While setting up (`ready_tick` > 0) the vehicle takes no orders: the shared id helper
(`Sim._own_rows`) leaves it out, so a STOP or MOVE that names it skips it (the deploy is
committed). It can still be targeted, hit and killed, as a vehicle, with its own hp and armour. It
does not move: its tiles are blocked, and INTEGRATE refuses a step into a blocked tile. If it dies,
`Buildings.unblock_dead` restores the reserved tiles from `deploy_cell` (a dead row in set-up that
does not carry the DEPLOYED mark), so the map is as it was.

### 4. Placement for a deploy
`Placement.reason` gains one last parameter, `deployer_row: int = -1` (appended with a default, so
no caller changes). With a row given:
- the TOO_FAR test is skipped (no build reach: that is the point of the vehicle);
- the deployer's own disc does not count for OCCUPIED (it stands on the spot); every other mobile
  row still does, own ones too, exactly as for a PLACE;
- everything else is today's rule: OUTSIDE, GROUND (terrain, ramps, other buildings and
  reserved footprints, all through the move cost), OCCUPIED, CAP, and P795's exit and dock tiles of
  every building, any owner, once P795 is merged (it lives inside `reason`, so the deploy form
  inherits it).

### 5. The conversion (`Deploy.finish`, REMOVE, right before `remove_dead`)
For each row in set-up whose `ready_tick` <= stamp and whose hp is above 0 (a vehicle killed this
tick in FIRE does not deploy):
- the vehicle gets hp 0 and the mark `Deploy.DEPLOYED` (-6, the next free mark after ADR 0056's;
  DIED flag 6): `remove_dead` takes it out in the same REMOVE, `count_losses` counts no loss, and
  the view draws no wreck and no crater;
- the HQ is appended complete through `Buildings.add(owner, deploys_to, col, line, true)`: SPAWNED,
  `had_producer`, tiles (already 0), mines; its hp is the vehicle's share,
  `ceil(hq_max_hp * hp / vehicle_max_hp)`, at least 1 (a hurt vehicle gives a hurt HQ, so a deploy
  is never a free repair);
- event `DEPLOYED` (10: `[10, vehicle id, HQ id, x, y, owner, 0, 0]`), for the view's selection
  handover and fold-out;
- `stat_built` does not count it again (the vehicle was counted when it was built).

Doing it in REMOVE, not ECONOMY, means no dead vehicle row is left for one tick inside a building
for TARGETING and FIRE to see (the Phase 3 pitfall of a row killed outside REMOVE). From the same
tick the HQ makes power (ECONOMY's `Power.run`), is a STRUCTURES producer and keeps its owner alive
(PRODUCTION's `Outcome.run`), and sees on its owner's next fog turn. Appending before the
compaction is safe: the new row has hp above 0 and ascending id.

No undeploy: a Headquarters never packs up again (scope guard).

### 6. What the player and the AI know: `Placement.known_reason`
The ghost (§8) and the AI must judge a spot by what that player knows, or the ghost would show
units and buildings under the fog anywhere on the map. A pure function beside `reason`, used
through `PlayerView.deploy_placement(vehicle_row, col, row, lag_ticks)`:
- GROUND from the terrain (buildable flag, foot cost of the terrain, ramp clearance) plus the
  footprints the player knows: own buildings and reserved own and seen footprints, seen enemy
  buildings, and last-seen records (`ghost_*`) (2026-12-01, P861b: seen set-ups are reserved
  too);
- OCCUPIED from own mobile rows and seen enemy mobile rows only, the deployer left out;
- P795's exit and dock tiles of known buildings;
- OUTSIDE and CAP as `reason`; no reach.

Today's PLACE ghost keeps `reason` (PlayerView's accepted leak near the own base). The sim's check
on arrival (§3) is the truth; a ghost that showed green over something unseen ends in a refusal
with feedback, never in a wrong building.

`PlayerView` shows an own row's `deploy_cell` and set-up progress always, and a seen enemy row's
only once its set-up has started (the vehicle then stands on the spot); never an enemy's target
while it drives.

### 7. Victory: a living HQ vehicle keeps you in the match (answer 3 A)
`Outcome.run`'s rule becomes: a player whose `had_producer` is 1 is defeated when they own **no
complete building that produces a tab and no living row whose type can deploy**
(`type_deploys_to` >= 0, hp above 0, no removal mark). A vehicle that is driving, setting up or
still in its factory's door counts; one in a queue does not; a site still does not. Surrender, a
draw on the same tick and the end of the match are unchanged.

The scan for vehicles runs only for a player who owns no producer (the rare last stand), so the
usual tick pays nothing new. Words: GDD "Victory: the enemy has no Headquarters, no production
building and no HQ vehicle left." The pause card's goal, `winning-destroy` and the Sell question on
the last production building (`buildings-sell-last`: no question while you own an HQ vehicle) follow.

Risk: a player can hide the last vehicle to drag a lost match on. The vehicle is slow, unarmed and
seen by every enemy unit and building near it; the AI hunts it (§11). Question 3's grace time (B)
and reveal (C) were not chosen; they stay the fallback if P868 shows matches dragging on.

### 8. Touch UI (landscape and portrait, ADR 0015)
- **DEPLOY on the command bar** (the selection panel, `CommandBar.ORDERS`): a new order, 56 x 48 dp
  (at least 48 dp, as every order button), glyph `glyph_deploy` (hand SVG: a folded box opening into
  a 3x3 diamond) over the word DEPLOY. Shown while the selection holds an own HQ vehicle that is
  not setting up; it acts on that vehicle only (a player owns at most one, answer 2 B; the
  lowest id, should the limit ever be lifted). It wraps
  into the bar's second row like every order. Hidden during the set-up; the vehicle's chip shows a
  progress ring then.
- **The deploy aim** (an order aim with a ghost): tap DEPLOY, the HQ's ghost appears with its
  footprint centred on the vehicle's tile. It follows the placement ghost's rules (`touch-ui-rules`,
  "Building placement"): drag from the ghost moves it 64 dp above the finger (`ghost_lift_dp`),
  snapping to tiles; a tap on the ghost leaves it; a tap in the grab ring or on the ground moves it
  there; edge pan; pinch and two-finger pan as always; the long-press box is off.
- **Red or green** as building placement: green with a solid outline when
  `PlayerView.deploy_placement` says OK; red with a hatch and the reason's glyph (never colour
  alone): outside the map, bad ground or built on, a unit there, the building cap. No "too far"
  reason exists for a deploy. Judged once per tile change, with `COMMAND_LAG_TICKS`.
- **Confirm and cancel:** the check mark and the X beside the ghost by `GhostControls`' column rule
  (each at least 64 dp, inside the safe area, never over the grab ring, hidden while dragging). The
  check mark is dimmed while the ghost is red. It sends exactly one DEPLOY and ends the aim; X, a
  second tap on DEPLOY, or the vehicle leaving the selection ends it with nothing sent.
- **Exclusion:** the deploy aim, placement, the strike aim and the order aims (Board, Unload, Mine)
  exclude each other. A turn of the phone keeps the ghost and its tile, as placement does.
- **Tap and long-press:** a hold never deploys; a long-press on DEPLOY does nothing; outside the aim,
  a tap on the vehicle selects it and a ground tap moves it (cancelling a deploy that has not
  started its set-up); during the set-up taps on it select it, orders skip it.
- **After the order:** an own dashed footprint marks the target while the vehicle drives (own
  player only). On `DEPLOY_REFUSED` it turns red with the reason glyph for `deploy_refused_ms`
  (`data/input_settings.tres`) and a toast says "Can't deploy here"; the vehicle stays selected. On
  `DEPLOYED` a selected vehicle hands its selection to the new HQ (a producer tap's rule: the
  drawer's tab follows, the drawer does not open).

### 9. Look and art (ADR 0023, ADR 0050, ADR 0053)
- **The vehicles** are artgen units (`tools/artgen/`, ADR 0023 §5, detail L2 per ADR 0050), 16
  directions, team panels by the key band (ADR 0050 A1-A13), the vehicle damage stages (ADR 0029
  §12), item cards from the model. Michael's look gate per side.
- **The fold-out (answer 4 A):** no new building art. The set-up's progress
  (`ready_tick` against `type_deploy_ticks`, from the snapshot) drives it, so it is the same after a
  resume and for a seen enemy:
  - the first `deploy_brace_percent` (40) of the set-up: the vehicle turns (view only) to the
    deploy heading and plays 3 **brace frames** in that one heading (outriggers or pads down, the
    load starting to lift);
  - the rest: the Headquarters' own sprite (Rigworks baked or SVG, Grid Hub SVG: whatever the HQ
    uses then) **rises out of the ground** in `deploy_rise_steps` (6) steps by region trim (ADR
    0029's sink, reversed, under its seam rule), behind the collapse dust ring; the vehicle hides
    under the dust at half time;
  - at the swap the HQ stands at full height, so nothing jumps; the vehicle's DIED (flag 6) draws
    nothing; no alpha fade (a batch split).
  - Reduced effects: no rise steps; at half time a dust puff and the HQ shows whole.
  - The view numbers live in `data/life_settings.tres`.
- **Option B** (a full fold-out sequence, 6 frames a side) was not chosen (answer 4 A). It stays
  the conditional row P865, run only if Michael asks for B later: Ironward's frames baked with the
  Rigworks (ADR 0053) and Facet's in artgen SVG, after P742 frees the page.
- **Original look, not C&C's MCV** (the `svg-art-style` edit): no cab-forward truck with a boxy rear
  body, no crane boom or folded crane arm on the vehicle and no crane swinging into place in the
  fold-out, no yellow-grey construction livery, no lid that opens like a box. The forms, in words
  before modelling (STYLE.md; the art rows P857 and P858 refine them under Michael's look gate):
  - Ironward: a long tracked crawler in dark gunmetal with a lattice drilling mast lying folded
    along its back over a winch house, four outrigger jacks at the corners; it braces on the jacks
    and lifts the mast.
  - Facet: a low six-wheeled white-ceramic flatbed carrying a folded hexagonal glass hub with solar
    petals stacked flat; it settles on four pads and the petals start to fan out.
  - Every picture is screened for resemblance at its look gate; the Rigworks' existing crane beam
    appears only as part of the rising hall.
- **Atlas.** The vehicles take an estimated 120-240 rows of the sorted page (16 directions each,
  measured against the Bunk Wagon and the Linecar in their rows), the brace frames 30-60; the rise
  needs none. The page has about 48 rows left with the relief band until P742 frees about 344, so
  the art rows measure with `IsoAtlas.planned_page` and wait for P742 if the room is not there.
- **Sound** for the fold-out is out of scope (a later row); the vehicle answers with its side's
  voice lines (ADR 0057) like any unit.

### 10. Names (answer 1: Spudder and Hubcar)
Original, in the factions' vocabulary (Ironward's oilfield trade: Rigworks, Rig Hands,
Wildcatters, Bunk Wagon, Shot Truck; Facet's grid: Grid Hub, Linemen, Linecar, Relay Post). Never
"MCV", "Construction Yard", "Mobile Construction Vehicle" or any other game's name.

| Candidate | Side | Meaning | Screening (architect's knowledge, 2026-11-30, as ADR 0023 §13 and ADR 0056 §15; no web or trademark search) | Recommendation |
| --- | --- | --- | --- | --- |
| **Spudder** | Ironward | a spudder rig starts ("spuds") a new well | no known RTS unit or building; not a C&C, Red Alert, Generals, StarCraft, Warcraft, AoE, CoH, Halo Wars or Dune name; no real military vehicle | **chosen** (answer 1): one word, true to the trade, says "starts something new" |
| Skid Rig | Ironward | a rig that is skidded to the next well | no known hit | good fallback; two words, "Rig" also in Mortar Rig |
| Rigmover | Ironward | the oilfield trade that moves rigs | no known hit | fallback; reads more like a truck than a base |
| **Hubcar** | Facet | the car that becomes a Grid Hub | no known hit | **chosen** (answer 1): pairs with Linecar and says what it becomes; risk of mixing it up with the Linecar at a glance |
| Feeder | Facet | a grid feeder line extends the grid to a new area | no known hit as a unit; a common word | fallback |
| Node Runner | Facet | a runner that lays a new grid node | no known hit as the pair; "Runner" alone is an AirMech unit (ADR 0060's screen) | fallback; longest |

Avoided on purpose: MCV, Construction Yard, Outpost (Dune II, KKND), Surveyor, Emissary and
Explorer (C&C 3's outpost vehicles), Crawler (C&C 4), Prospector, Sputnik and Nanocore (Red Alert
3), Dozer and Worker (Generals), Constructor, Builder, Nomad, Caravan, Forge Rig and Nexus Carrier
(ADR 0023 §13), Roughneck (Starship Troopers, ADR 0032 §6). All six fit the locked card's one-line
sash (ADR 0032; P859 runs `test_display_name_fit.gd`). Display names are in `defs_hash`, so the
names are picked before the data row merges. The lead adds the chosen two to the Phase 7 trademark
list.

**Screening of the chosen names: done 2026-11-30, from knowledge only** (the architect in P851, as
the lead asked; no web or trademark search, like ADR 0023 §13 and ADR 0056 §15):
- **Spudder:** a generic oilfield word (a small cable-tool rig that spuds a well). No game, no RTS
  unit or building, no consumer brand and no real military vehicle of that name is known.
- **Hubcar:** coined, from Grid Hub and the Linecar. No game, RTS unit, building or brand of that
  name is known; it is one letter from the common word "hubcap".
- Neither is a Command & Conquer or Red Alert name, nor one of the avoided names above. Phase 7's
  trademark screening is the final check; a name that fails there is replaced in data (P859's
  fields), which moves `defs_hash` once.

### 11. AI
- **Cope (this plan, all levels, P866):** the enemy's extra HQs are already targets (`AiIntel`
  offers every seen or remembered producer). New: a seen enemy HQ vehicle is offered as a target
  too, first when no enemy producer is known. `AiSearch` (P250c's close-out search) walks only
  sectors the AI has never explored; with the enemy alive and nothing known it now goes first to
  the point where an enemy HQ vehicle was last seen (`AiMemory`, an id and a tile, ints), then
  sweeps the enemy half's sectors again, explored ones too, in its mirrored order. Victory needs
  nothing else: the AI wins by the same `Outcome` rule.

  Amended 2026-12-01 (P866): the re-sweep covers the whole map, not only the enemy half. A
  vehicle can flee to any half, the own half included, so a sweep of the enemy half alone could
  never find it there. Once an own row has looked at the last seen tile and found it empty, and
  P250c's search has no unexplored enemy-half sector left, `AiSearch` walks to the sector of the
  whole map, explored or not and not yet swept in this round, whose centre is nearest that tile.
  Ties go by a key that both seats mirror (on a transpose map the key is reflected for the seat
  whose enemy lies to the west, as `AiEconomy` reflects its layout). A sector counts as swept when
  an own row comes within `search_visit_tiles` of its centre or after `sweep_hold_ticks` of
  marching; when every sector is swept a new round starts, and a new sighting starts afresh.
- **Rebuild (this plan, Normal and Hard, P867; answer 6 A):** with no Headquarters left but a
  vehicle factory and the radar, the AI queues one vehicle and deploys it at its old base anchor or
  the first spiral slot `known_reason` accepts. Without it the comeback would belong to the human
  only.
- **Expansion** (forward bases at contested fields) is a later row on the lead's follow-up list,
  after the balance run shows what the feature does.

### 12. Hashes, formats and goldens
- **State:** one hashed row column, `deploy_cell` (0 = none; the cell + 1), compacted with the rows
  and copied into the snapshot. The next free `STATE_FORMAT` at merge (P791 took 9 and P701a 10,
  so 11 unless another row lands first; Context), and `KNOWN_FORMATS` in the sanitizer's `dump.h`
  (a one-line native edit: the native checklist and clang-format apply). `carry_mode` and
  `ready_tick` are reused.
- **Commands and replays:** type 21, the generic encoding; `Replay.FORMAT` stays 4. A replay or
  resume file of an earlier build is refused by its `defs_hash`, as for every data change.
- **defs_hash:** three type tables and, in P859, two types with their display names.
- **Events** 10 and 11 are runtime (`events` is not hashed); removal mark -6 and DIED flag 6.
- **Goldens:** P852 (the column) re-pins exception 10's list (`golden_hex` in
  `data/dev/perf_gate.tres`, `TICK_0_SEED_1`, the `STATE_FORMAT` pins, `KNOWN_FORMATS`) and, under
  **exception 34**, every other state-hash pin (`bases_golden_hex`, `air_golden_hex`, the guide's
  `GOLDEN_HASH`/`GOLDEN_TICKS`, the smoke-run pins, the replay and resume fixtures). P859 (the
  types in the rosters) re-pins under exception 34 every pin of a scenario that loads
  `data/factions/*.tres`; the frozen arenas do not move (if one does, the row stops and asks). P867
  (AI rebuild) re-pins AI-vs-AI trajectories under exception 34 and re-baselines in Actions. The
  rows P853-P856 move no golden (no scenario has the type yet).

### 13. Determinism and budget
- 15 Hz, integers only (milli-tiles, ticks, hp); no randomness (the AI's own draws stay in its
  `DetRandom`); rows ascending; contention is ordered: a lower row's set-up reserves first and a
  later one meets GROUND.
- Per tick: `Deploy.run` and `Deploy.finish` are one compare per row (at most `max_rows` 256);
  `Outcome`'s vehicle scan only in a last stand; no allocation; no kernel changes (TARGETING,
  INTEGRATE, SEPARATION, FOG and FLOW read the vehicle as any unit and the reserved tiles as any
  building).
- One vehicle at a time per player keeps the 150-unit budget untouched (it counts toward
  `unit_cap` like any unit).
- View: the ghost is judged once per tile change; the fold-out writes one region per step; no new
  draw call, no material, no modulate.

## Consequences
- Matches gain a comeback and an expansion move; a match can last longer when a base falls, and
  the balance run's match length (Michael's 12-15 minutes AI-vs-AI band) is re-checked (P868).
- Every golden moves twice (P852 layout, P859 types) and AI trajectories once more (P867), each
  listed in its PR.
- The sim gains one module (`Deploy.gd`), one column, one Command, two events and a mark; no kernel.
- The `svg-art-style` ban and three ADR 0023 rows are superseded; the look rules of §9 replace them.
- Atlas room is the binding art constraint; the art rows may wait for P742.

## Alternatives considered
- **Deploy only where the vehicle stands.** Simpler input, but a drive-then-deploy is two orders
  and two waits on a phone. Kept as the aim's default (the ghost starts on the vehicle).
- **Convert into a construction site** (ADR 0026's place-first path). A site keeps nobody alive,
  counts against `construction_sites_max`, needs a build time the HQ type has not got, and draws
  scaffolding: four exceptions to one rule.
- **Swap at once and black the HQ out** (`offline_until`) for the unfold. Reuses skips, but the HQ
  would look and fog like a Dusk Array victim; a discriminator would be needed anyway.
- **Set up without reserving the footprint**, checking again at the end: a passing harvester would
  cancel the deploy; pushing units out would make them jump.
- **Full Placement check at Command time:** a dropped DEPLOY would leak what is under the fog.
- **Undeploy (HQ back into a vehicle):** not asked for; more art and rules.

## Questions for Michael
All answered on 2026-11-30: Michael wrote "Ja til anbefalingerne" (yes to the recommendations),
so each takes its recommendation (above, "Michael's answers"). The look gates remain.

1. **Names.** Ironward: A **Spudder** (rec.), B Skid Rig, C Rigmover. Facet: A **Hubcar** (rec.),
   B Feeder, C Node Runner. Or your own; it is screened before use. **Answered 2026-11-30: A and
   A, Spudder and Hubcar** (screened from knowledge, §10).
2. **Limit.** A no limit beyond the building and unit caps; **B one HQ vehicle at a time per player,
   queued ones counted, no cap on Headquarters (rec.)**; C B plus at most 3 Headquarters. B keeps
   the AI simple, keeps a swarm of vehicles from creeping the build reach across the map and bounds
   the "hide the last vehicle" stall; the price limits the rest. C if you want bases to stay few.
   **Answered 2026-11-30: B.**
3. **Victory.** **A: a living HQ vehicle keeps you in the match (rec.)**; B: it keeps you in only
   for a grace time (say 90 s) after your last production building falls; C: as A, but while it is
   your last asset it shows on the enemy's radar. **Answered 2026-11-30: A.**
4. **The fold-out look.** **A: the vehicle braces (3 frames), then the HQ rises from the ground
   behind dust, about 30-60 atlas rows (rec.)**; B: a full fold-out, 6 frames a side, about 300-450
   rows, after the atlas trim; C: only a dust puff and the swap. **Answered 2026-11-30: A.**
5. **Choosing the spot.** **A: tap DEPLOY, drag the ghost anywhere, the vehicle drives there and
   deploys (the ghost starts on the vehicle) (rec.)**; B: it deploys only where it stands.
   **Answered 2026-11-30: A.**
6. **The computer opponent.** **A: it copes with your extra HQs and vehicle, and on Normal and Hard
   it rebuilds a lost HQ with its own vehicle, in this plan (rec.)**; B: it copes only and never
   builds one; C: A plus forward bases at contested fields now. **Answered 2026-11-30: A.**
7. **Numbers.** Cost 2,500, needs the radar, Ironward 1,500 hp at 0.7 tiles/s and 3 s set-up,
   Facet 1,100 hp at 1.0 tiles/s and 2.4 s; the HQ starts with the vehicle's share of health.
   **Yes (rec.)**, or your changes; the balance run tunes them afterwards. **Answered 2026-11-30:
   yes.**
8. **Look gates.** Screenshots per art row (each vehicle in 16 directions, own and enemy colour,
   zoom 0.75 / 1.0 / 2.0, upright and sideways) and the fold-out on the phone preview before merge.
   **Yes (rec.)**. **Answered 2026-11-30: yes.**
