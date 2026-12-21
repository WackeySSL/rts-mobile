# ADR 0055: Playable high ground, a natural landscape and a skirmish map generator

**In short, for Michael:**
- **Two heights.** Ground is low or high. High ground (a plateau, a raised corner, a ridge) sits
  one step up, the same 32 px as today's raised rock. Units and buildings can stand on it.
- **Cliffs and ramps.** The outer ring of every plateau is a cliff: nobody walks on it. Ramps,
  3 tiles wide and 2 tiles long, are the only ways up. A plateau with a base gets two.
- **High ground sees down, low ground does not see up.** To see onto a plateau you need a unit on
  its ramp or on top, or an aircraft over it. Once one of your units sees, all your units can
  shoot up. There is no range or damage bonus: the sight is the advantage.
- **Woods, houses, bridges.** Woods (today's scrub, now with trees): soldiers walk through,
  vehicles go round. Small abandoned houses block the way and cannot be destroyed. Bridges cross
  water, 3 tiles wide, and cannot be destroyed; rivers have bridges and fords.
- **No more fixed skirmish maps.** A generator makes a new map for every skirmish, from a number
  (the map seed). The same seed always gives the same map, so replays, resumed matches, a shared
  map code and later multiplayer store only the seed. Fixed maps stay for the tutorials, the
  performance tests and future missions.
- **Three landscape types** take the place of the three maps and keep their ids, so your
  trophies, wins and unlocks carry over: open plains, a river valley and highlands.
- **Both sides get a mirror image of the same land**, as seen on the screen: one player starts
  at the left corner, the other at the right corner (question 7).
- You decide 16 questions at the end. Every one has a recommended answer.

Status: **accepted, 2026-11-28** (Michael: "Ja til alle", every question answered with its
recommended option A; see the end). Written by the architect in row P680 on branch
`claude/p680-highland-plan` (base `main` at 05c900a4). Plan:
`docs/plans/2026-11-28-highland-landscape.md`.

**Michael's decisions** (2026-11-28, through the lead, translated from Danish):
1. Rock must not look like man-made walls. It is used as natural landforms, for example a whole
   corner of the map raised, or water lying right up against a cliff edge. The landscape is
   natural and realistic.
2. High ground is playable now, not scenery: "B, so we don't have to redo the map landscape again
   afterwards. There must be ramps up to the raised map landscape."
3. "The landscape must also have bridges and trees and small abandoned houses."
4. Still in force: ADR 0053 §7 option C (real occlusion and silhouettes, "we're making the best
   game"), and silhouette look B (55 % alpha plus a screen-space hatch), the default on
   `claude/p656d3-silhouettes` (744d5d70).
5. 13:35Z: "We need more than 3 maps. It would be best with a generator that just generates maps,
   so we have no fixed maps. That way the game feels new every time you play it. Fixed maps are
   only for when we build mission maps."

**Amends** (dated notes placed when this ADR is accepted; no accepted line is rewritten):
- ADR 0053 §7, amendments A1, A4, A5, A7, A8, A9 and A10 (§9 below says what holds and what
  changes in each). A2, A3, A6 and A11 hold and are extended.
- ADR 0008 §1 (the map as text): a second layer, `heights`, beside `rows` (§2).
- ADR 0007: `STATE_FORMAT` 8 (§15). `Replay.FORMAT` 4 (§12).
- ADR 0042: the resume file carries the map spec (§12).
- ADR 0033: the facing rule must be equivariant under the transpose too, if question 7 is
  answered A (§8).
- ADR 0054 and the progression data: the map ids `kestrel_flats`, `map_2` and `map_3` name
  landscape types from now on (§13). No key changes.
- `docs/GDD.md` "Maps (MVP)" is rewritten in row P699 after acceptance.

**Holds unchanged:** the sim/view split, the 15 Hz integer tick, `DetRandom` only, Commands only
(no new Command), balance numbers in `data/`, the one sorted world on one page with no material
(ADR 0023 §2, ADR 0053 §4), silhouette look B, the ground kit's per-cell piece choice (ADR 0053
§7), the tutorials and their maps.

## Context
- **Today's rock** (ADR 0053 §7, A1-A11, merged behind `walls_enabled`, off): every rock cell
  rises 64 texels (32 world px, one diamond height) and blocks every move class. Walls sit in
  `WorldSort`, one `Node2D` per diagonal d = c + r at y = (d + 1) x 16. Fog shows a wall lit, dim
  or hidden. A unit hidden behind a wall shows a silhouette (one shared shader at z 11, the exact
  three-cell cover test, `WallCover`). `WallCover.ground_at` resolves taps on walls. Aircraft
  shadows lift to z 19 on wall tops. `GhostMemoryLayer` is at z 12.
- **Today's maps** draw rock as 1-2-cell lines, 2 x 2 blocks and square rings round ore fields
  (Kestrel Flats, Heron Fords, Curlew Crags). Michael rejects that look. Every skirmish map is an
  exact half turn (`tests/sim/test_map_fairness.gd`), starts sit at the top and bottom corners of
  the screen, and the AI builds by half-turned spiral slots (`AiEconomy._turned`) and guesses
  the enemy base at the point mirror (`AiMemory.mirror`).
- **Terrain data** (`data/terrain/standard.tres`): grass `.`, sand `:` (both buildable), scrub `^`
  (foot only, cost 10/0/0), rock `#`, water `~` (both blocked), ore `o`. The sim stores a terrain
  index and a move cost per class per cell (`World.terrain`, `move_cost`), hashed through the map
  digest (`WorldHash.map_digest` over `MAP_ARRAYS`).
- **What is native** (ADR 0013): FLOW, SEPARATION, INTEGRATE, TARGETING and FOG have C++ twins.
  All of them read passability from `move_cost`. Only FOG would need a new rule.
- **The ground kit** chooses each cell's pieces from the cell's and its 8 neighbours' terrain and
  a fixed cell hash. A whole-map bake was rejected (183 MB, ADR 0053 §8 Alternatives). So any
  layout can be drawn from the kit, with no per-map bake.
- **What keys on a map id:** `MapCatalog` (`data/maps/catalog.tres`), the map select and its
  preview (P666b, #727), the deploy card, `MatchSetup.map_id`, the trophies' `WIN_GRID`
  (`data/meta/trophies.tres`: "a Hard win on each map"), `CareerStats.wins_grid`, the rank
  unlocks (`map_2` at rank 2, `map_3` at rank 4), the smoke's `--map`, the balance workflow's
  maps and about 30 test files. `game/ai` names no map.

## Decision

### 1. The height model in the sim
- **Two levels: low and high.** One step is exactly one diamond height, 32 world px, the raise
  ADR 0053 A1 already uses. A third level would rise 64 px; from 33 px on, a raise covers ring 2
  behind it as well, and the exact three-cell silhouette test and the per-diagonal sort (A4, A7)
  no longer hold. Two levels are also the most readable on a phone.
- **`World.height`**, one byte per cell, in `MAP_ARRAYS` (hashed through the map digest):
  - `LOW` 0;
  - `RAMP` 1: a slope between the levels, walkable;
  - `HIGH` 2: plateau ground, walkable;
  - `CLIFF` 3: a high cell with a low cell among its 8 neighbours (a ramp is not low). Derived
    at load, never authored. Blocked for every ground class (`move_cost` 0); the air plane stays
    open (ADR 0036 §4).
- **Why the cliff is a band of cells and not an edge between cells.** No walkable high cell is
  then ever a neighbour of a walkable low cell, so every continuous move from low to high passes
  a blocked cell or a ramp. Movement, separation, line checks, flow fields and their C++ kernels
  already treat a blocked cell correctly (rock works this way today), so **no movement code and
  no movement kernel changes**. Per-edge blocking would change FLOW, INTEGRATE, SEPARATION and
  the line checks in both twins (Alternatives). Visually the band is right too: a raised cell's
  front face covers its own ground diamond, so the cliff face stands on the cliff cell, and its
  top reads as the crest of the plateau.
- **A ridge** is a high strip one or two cells wide: all of it is `CLIFF`, so it is an impassable
  natural ridge with faces on both sides. Ridges replace the old straight rock lines.
- **Rock `#`** stays (tutorials, perf fixtures): a raised, blocked low cell, used by new maps only
  as small irregular outcrops. Rock, water, ore and bridges may stand only on low cells.
- **Heights never change during a match.** `set_terrain` keeps a `CLIFF` cell at cost 0.
  Buildings write and restore `move_cost` only on their footprint, which can never hold a cliff.

### 2. The map format: a `heights` layer beside `rows`
- `MapDef.heights: PackedStringArray`, the same size as `rows`, one character per cell: `0` low,
  `1` high, `r` ramp. Empty means every cell is low, so every existing map keeps its file
  unchanged. Hand-editable and mirror-checkable in the same way as `rows`.
- **Validation** (`MapDef.validate`, through a pure static helper `game/sim/MapRelief.gd` that
  `WorldLoad`, the generator, the view and the tests share):
  - only those three characters, the same size as `rows`;
  - `#`, `~`, `o` and the bridge terrain only on `0` cells;
  - **ramps:** each ramp component (4-connected) is a rectangle along one grid axis, 2 to 4 cells
    across (`ramp_width_min`, `ramp_width_max` in the map rules data) and 1 or 2 cells long. One
    long side borders walkable high cells, the opposite side borders low cells. Ramp cells are
    on passable, non-blocked terrain;
  - every walkable high component touches at least one ramp (no unreachable mesa holding
    walkable ground);
  - **no diagonal pinch:** two high cells that touch only at a corner, with low cells on the
    other two cells of that 2 x 2, are refused. The kit cannot draw it, and it breaks the prism
    cover rule;
  - no start footprint and no ore cell in ring 1 behind a raised cell (A1's rule, kept).
- The ramp's direction is derived (the axis towards its high side), never stored.
- `MapDef.relief: bool` (view only, like `ground_look`; `WorldLoad` never reads it): whether the
  view raises this map's rock and draws its relief. Generated maps, the showcase map and the perf
  fixtures set it. The tutorials and the retired fixed maps do not, so their straight rock stays
  flat (§13).

### 3. Movement and pathfinding
- Unchanged code: cliffs are cost 0 like rock, ramps and bridges are ordinary passable cells.
  FLOW, SEPARATION, INTEGRATE and the line checks, in GDScript and C++, need no edit, so the twin
  rule triggers no port row.
- **Performance:** a plateau adds blocked cells, as rock does today. Flow fields are integer
  Dijkstra over the same grid, so their cost per cell is unchanged. Longer detours through ramps
  mean somewhat more cells integrated per field; `flow_cells_per_tick` time-slices that as today.
  No timing figure is claimed; CI's perf report and the phone card (P692) are the check.

### 4. Vision: high ground sees down, low ground does not see up
- **The rule.** A cell of height `HIGH` or `CLIFF` is stamped into a player's sight only by a
  viewer that sees up: its stamped cell is `RAMP`, `HIGH` or `CLIFF`, or its type flies (move
  class AIR). Every viewer sees `LOW` and `RAMP` cells as today. A player's sight is shared by
  all its units, so one spotter on the ramp, on top or in the air lets the whole army acquire and
  shoot targets up there: `Targeting.sees` reads `fog.visible`, so targeting needs no change.
- **Where it lives.** `FogGrid.stamp` (the reference, also called by `World.prepare`'s first stamp
  and `World.remove_dead`'s unstamp) and the FOG kernel's stamp in `core/fog.cpp`, in one PR with
  the lockstep test (ADR 0013 §5). The signature does not change: the stamp reads the stamped
  cell's height and a per-mask "flies" byte that `FogGrid.configure` builds from the types. Stamp
  and unstamp of one row read the same static facts, so the counts stay symmetric.
- **Cost.** A viewer that sees up walks its spans as today. A low viewer reads one height byte
  per cell it walks. A map with no high cell takes the old path. `stats[FOG_CELLS]` still counts
  the cells walked, so the stat does not move.
- The satellite and the strike reveals (ADR 0036, ADR 0023) reveal every height, as from the sky.
- Easy and Normal AI read only their own player's sight (ADR 0010), so the rule binds the AI too.
- **Flat maps are unaffected:** with no high cell the stamp walks exactly the old cells, so no
  golden moves in that row (asserted).

### 5. Combat: no high-ground modifier
No range bonus and no damage or hit-chance change: the sight rule is the advantage, it needs no
new number, and it reads on a phone ("you cannot shoot what you cannot see"). A range bonus from
above is the lever if the balance runs show plateaus are too weak (question 1, option B).

### 6. Building on relief
- Buildings may stand on `HIGH` cells of buildable terrain. A footprint can never span levels,
  because the levels are separated by cliffs and ramps.
- **Ramp clearance:** a ramp cell and every cell orthogonally next to a ramp cell are not
  buildable (the rule int `ramp_clearance_tiles`, 1, in `data/rules.tres`). So no player or AI
  can seal a ramp with one row of buildings. `Placement` reads `height` through `PlacementInput`;
  the AI places through the same rule.

### 7. Woods, houses and bridges (terrain data)
- **Woods** are today's scrub `^`, re-skinned: trees stand on it (one to three per cell by the
  cell hash, some cells undergrowth only). The rule stays foot only (cost 10/0/0). No vision
  effect. The id `scrub` stays, so no data or test changes; the text calls it woods.
- **Houses:** a new terrain `house`, symbol `H`, cost 0/0/0, not buildable. One house per cell,
  in hamlets of 2 to 5. They cannot be destroyed or garrisoned (question 4).
- **Bridges:** a new terrain `bridge`, symbol `=`, cost 10/10/10, not buildable, only on low
  cells. A bridge run crosses water along one grid axis, 2 to 4 cells wide (3 by default), with
  land at both ends. The deck is a flat ground piece over water (it rises 0, ADR 0053 A2).
  Indestructible (question 5). Rivers get bridges and fords; fords stay sand.
- The two terrains are appended to `data/terrain/standard.tres`, so no index moves.

### 8. Symmetry and fairness
- **For two players the generated maps and the showcase are transpose-symmetric**, (c, r) to
  (r, c), and not half turns (question 7, recommended A). The transpose is a left-right mirror
  on the screen: what faces the camera on one side faces the camera on the other. Under a half
  turn the second seat sees the back of every cliff and every ramp towards the centre, so its
  approach is hidden behind its own plateau, and the human may sit in either seat. With relief,
  the half turn is no longer fair to the eye.
- Starts lie on the anti-diagonal (c + r = size - 1): the left and the right corner of the
  screen. There the point mirror and the transpose agree, so `AiMemory.mirror` estimates the
  enemy base correctly on both kinds of map.
- `MapDef.symmetry` (`half_turn` or `transpose`) is static map data. The sim copies it into the
  World as an unhashed scalar for `PlayerView`, so the AI knows its frame with no map-specific
  code. The fairness and seat tests check each map against its own symmetry.
- **The AI's build layout** must mirror with the map. Today's spiral turns by quarter turns,
  and no rotation is a reflection. `AiEconomy` gains a reflected frame for transpose maps, so
  the two AI bases are each other's mirror images (P684).
- **ADR 0033's facing rule** (nearest side towards the map centre) is geometric, so it is
  equivariant under the transpose, except for ties on an exact diagonal. P684 checks the tie
  rule on transpose maps and changes it only if a test shows the bias. A change that moves
  `bases_golden_hex` is a named re-pin.
- With four players later, the maps would be symmetric about both diagonals. Out of scope.

### 9. The view: relief in the sorted world
All of this is presentation. It reads the snapshot's `height` (static per match, aliased once)
and never writes the sim.
- **Lift.** A pure static helper, `game/view/Relief.gd`, gives each world point its lift: 0 on
  low cells, 32 px on high and cliff cells, and on a ramp a linear rise along its axis (0 to 16
  to 32 px over a two-cell ramp). Units, buildings, health bars, effects and projectiles are
  drawn at their ground point minus the lift. A projectile's lift is interpolated between its
  launch and its target over its flight, so it does not jump at a cliff edge.
- **What is drawn where** (one batch, one page, no material, as A4 and A5):
  - **Plateau tops**: the kit's base and blend pieces of the cell's terrain, drawn 32 px up as
    frames of `PAGE_SORTED`, in the A4 row nodes (one per diagonal, at y = (d + 1) x 16).
  - **Cliff cells**: the top with a ragged crest on its open edges, and the rock face on each
    front edge whose neighbour is lower (today's `wall_face` pieces, re-baked with the crest).
    A cliff whose foot is water gets the same face and a foam line on the water cell (a flat edge
    piece of the ground layer).
  - **Ramps**: sloped pieces per direction (four), each with its side cheeks. The wall kit treats
    a ramp neighbour as raised when it picks a face, so no full face stands where the ramp is.
  - **Rock outcrops**: as A1-A3.
  - **Trees and houses**: sorted props on their cell (lifted on high ground), frames of
    `PAGE_SORTED`.
  - **Bridges**: flat deck pieces in the ground layer, over the water piece.
- **The sort rule for lifted objects.** A unit or building standing on high ground sorts at its
  ground y plus its lift plus a pad (`Relief.SORT_PAD_PX`, 8; 40 px in all on a plateau). So it
  is drawn after every top of its level that it overlaps; a flat top never hides an object of
  its own level. It is drawn before a low object in front of the cliff, which stands at least two
  cells nearer. Units on a ramp scale the pad with their lift. A brute-force overlap test on
  crafted relief and on the quality-suite maps checks both directions (§16). The engine sorts the
  rig node; the sprites are offset by the lift and the pad, so `MODEL_MATRIX` is not the ground
  point of a lifted rig (see silhouettes).
- **Shadows and rings of lifted rigs** are drawn inside the sorted world, as the rig's first
  children: the shadow frame is already on `PAGE_SORTED`, and the selection ring art is packed
  there once. So they lie on the plateau top and not under it, with no batch break. A low rig
  keeps its shadow at z 2 and its ring at z 3, as today. Decals and craters on high cells are
  drawn as one strip per diagonal row in the sorted world, each after its row's top and before
  the units on it.
- **Fog.** Every relief piece and every prop takes A6's three states (lit, dim, hidden) from its
  cell. "Hidden" shows the fog's black at the flat cell. A relief look never falls back to flat:
  a look without its own relief pieces uses the standard look's, because high ground with units
  on it cannot be drawn flat. (Rock alone may still fall back to flat, as A1 says.)
- **Silhouettes** (A7, look B): a low ground unit behind a raised cell shows one, exactly as
  today. The raised mask is rock, `HIGH` and `CLIFF`; ramps are not in it. A lifted rig (lift
  above 0) shows none: nothing of its own level hides it, and its node is no longer at its ground
  point.
- **Taps** (A8): `WallCover.ground_at(p)` is extended. On a walkable top or ramp it returns the
  exact ground point under the finger (the flat inverse of p moved down by the lift, two
  fixed-point steps on a ramp), not the cell centre, so a move order lands where the finger is.
  On a cliff or rock it returns the cell centre as today. **Placement uses it too**, and the
  ghost is drawn lifted, so a site on a plateau is placed where it is seen. This replaces A8's
  "placement keeps the flat inverse".
- **Air** (A9): aircraft at z 20 unchanged. A shadow over high ground is drawn lifted at z 19,
  as over a wall top today. Remembered enemy buildings (`GhostMemoryLayer`, z 12) on high cells
  are drawn lifted.
- **Minimap and preview:** `TerrainPalette` gets a lighter tone for high ground, a darker line
  for cliffs, and colours for bridges and houses. `MinimapImage`, `MapView` and `MapPreview`
  read `height`.
- **Budgets:**
  - **Draw calls:** relief, props, lifted shadows and rings +0 (one page, no material). The
    silhouettes keep A10's +1 while any is on screen. So the forecast stays 18 / 19 / 25 (A10,
    after P656d3). P692 checks the figure on a relief perf scene.
  - **Sorted items:** at most cols + rows - 1 row nodes (127 on 64 x 64), as A4. The relief
    sprites are pinned per map: at most 2,400 on a 64 x 64 map over the quality suite (replaced
    by two caps, see the 2026-12-21 WOOD2 amendment). The lever,
    if the phone card shows the CPU cost, is to draw each row's tops in its row node's own
    `_draw()` (one canvas item per row).
  - **Page:** the relief band (lit and dim) at most 640 rows of 4096 px, so the cross-faction
    `PAGE_SORTED` stays under 3,584 rows (today about 2,756 plus A5's walls). Levers: dim by
    `self_modulate` instead of baked copies, if the web preview shows it keeps one batch (it
    halves the band); tighter packing of trimmed pieces.
  - **150 units at 60 fps:** the relief is static (made at match start), with no per-frame
    script work except one lift lookup per moving rig (a cell read and, on a ramp, one multiply).
    No timing claim; the phone card on a relief scene (P692) is the gate.

- **ADR 0053 §7's amendments, one by one** (dated notes at acceptance):
  - **A1** holds (32 px, ring 1, every rock cell rises) and is extended: `HIGH`, `CLIFF` and
    `RAMP` cells rise too. "When the map's look has the wall pieces" becomes "when the map sets
    `relief`" (§2). Its per-map counts (kestrel 119, curlew 281, heron 60, basics 13, drills 6)
    stay as fixture pins. "No start cell and no ore cell in ring 1" becomes a generator rule.
  - **A2** holds: no ground piece rises. The bridge deck and the foam line are flat ground
    pieces.
  - **A3** holds and is extended by the crest, ramp, foam and prop pieces (§10).
  - **A4** is extended: plateau tops, ramps and props join the row nodes; lifted objects sort
    with the lift and the pad. Its premise "a unit's ground point is never inside a rock diamond"
    now holds for low units only; lifted units take the sort rule above.
  - **A5** is superseded in its budget: the band of at most 224 rows becomes the relief band of
    at most 640 rows, the page still under 3,584. One page, no material, as written.
  - **A6** holds and applies to every relief piece and prop.
  - **A7** holds for low units (look B). It is extended by the mask (rock, `HIGH`, `CLIFF`) and by
    "a lifted rig shows none".
  - **A8**: taps are extended to exact points on tops and ramps; "placement keeps the flat
    inverse" is superseded (placement uses `ground_at`, the ghost is lifted).
  - **A9** is extended: air shadows lift onto high ground; remembered buildings on high ground
    are lifted; field props stay at z 1 (no ore on high ground, question 3).
  - **A10** holds: +0 for relief, the forecast 18 / 19 / 25; P692 re-checks it on relief.
  - **A11** holds and is extended by §16.

### 10. Art: the relief kit and the props
- Baked with `tools/prerender` in the pinned container (ADR 0053 §5), with P653's cliff method
  as re-baked in P656d4 (strata, ragged edge, flat top) for the faces, so cliffs, ridges and
  outcrops share one rock.
- New pieces per look: crest pieces per top terrain (grass, sand, woods); faces as today; foam
  foot; ramps in four directions (low and high half, left, middle and right column, cheeks);
  trees (4 to 6 variants); houses (4 variants, abandoned: broken roofs, no lights); bridge decks
  and piers per axis.
- Same-scene check (ADR 0053 §8) with the new pieces. Michael's look gate on the sheet.
- Legal: our own models, no reference to any existing game's houses, bridges or cliffs. Houses
  are generic rural ruins.

### 11. AI
- **No map-specific code** (a test greps `game/ai` for map ids and asserts none).
- `PlayerView` gets the static relief facts: `height`, the ramps (foot and top cell per ramp,
  the plateau they lead to) and a ground distance (tracked BFS from the own Headquarters over the
  static map, buildings ignored, computed once).
- **Economy:** ore fields and expansions are ranked by ground distance, not straight-line
  distance (a field across a cliff is far).
- **Army:** a target on a plateau gets a staging point at the foot of the nearest ramp by
  ground distance. The wave gathers there and climbs as one group, with no trickle. A unit hit
  from an unseen high cell (`AiUnseen`) sends its group up the nearest ramp of that plateau.
- **Scout:** the scout visits each plateau's ramp top once, so the AI's memory covers high
  ground.
- Placement keeps ramp clearance through the shared rule (§6).

### 12. The map generator
- **Where it runs.** A pure static module in `game/sim/mapgen/`: no Node, no float, no time, no
  `randi`/`randf`, no Resource load inside. It is called **once, on the main thread, before
  `World.from_scenario`**, never inside `Sim.step` or a `TickJob`. Each machine, each replay and
  each future peer runs the same code. A pre-generated pool made by a tool was rejected
  (Alternatives): it would not be "new every time".
- **Input:** a `MapSpec` (generator version, map seed, landscape type, size, player count) and
  one `DetRandom` stream. The stream is made outside `game/sim` by the `DetRng` factory, as
  `DetRng.create(map_seed, DetRandom.STREAM_MAPGEN)`, a new stream id 2 beside ADR 0007's
  `STREAM_SIM` 1 and `STREAM_AI_BASE` 100. The
  landscape type's numbers come from `data/mapgen/<type>.tres` (`MapGenPresetDef`), loaded by
  the caller and passed in: sizes, counts, thresholds, distances, ore yields. No balance number
  lives in code.
- **Output:** a `MapDef` (rows, heights, field kinds, look, `relief` on, symmetry) and the start
  tiles. The caller fills a template scenario per side pairing (factions, rules, spawn types,
  team triads) with the map and the start tiles.
- **The map seed is separate from the match seed** (question 12): the same map can be played
  again with fresh in-match randomness.
- **Versions.** `MapGen.VERSION` is an int that moves with every change to the output. The spec
  carries it. An app generates only its own version. A replay, a resume file or a map code of
  another version is refused with a short note ("made with another version of the game"), as the
  resume already refuses another app version (ADR 0042). Old generator versions are not kept
  (question 11). A golden test pins the digest of the generated maps of fixed seeds per version,
  so a change of output cannot pass unnoticed: it must bump `VERSION` and re-pin in the same PR.
- **Replays:** `Replay.FORMAT` 4 holds the map spec beside the scenario path. `Replay.play`
  regenerates the map. The resume file holds it through `MatchSetup.to_dict`.
- **Map code:** a short text such as `C56-7KQ3-M9TX` (type, size, seed in Crockford base 32,
  the version, and a check character). It is parsed and printed in `game/core`.
- **Building blocks** (integer only, organic by construction):
  - integer value noise: a lattice of `DetRandom` ints, bilinear in integers, thresholded;
  - cellular smoothing (majority passes) and opening and closing by one cell, so every feature
    is at least 2 cells thick: no 1-cell line, no single-cell hole, no square ring;
  - plateaus and raised corners from noise blobs; ridges as thin high strips; lakes and coasts
    (water against high ground gives a cliff into water); rivers as a meandering band;
  - ramps placed on plateau edges facing the routes (two on a plateau next to a start, one or
    two elsewhere); bridges and fords on rivers; woods in noise clusters; hamlets of houses near
    crossings and roads (roads as decoration, ADR 0053 question 4);
  - the generator draws one half and mirrors it with the map's symmetry, cell by cell in a fixed
    order, so both halves are exact images.
- **Landscape types** (presets; question 9):
  - `kestrel_flats`, open plains: low mesas, lakes, woods, hamlets;
  - `map_2`, river valley: a river along the symmetry axis with mirrored pairs of bridges and a
    ford on the axis, a gorge stretch where the river runs under a cliff;
  - `map_3`, highlands: raised corners on the axis, ridges, a central plateau, coast cliffs.
  - Sizes: small 48, medium 56, large 64 (question 10).
  - In this ADR's first version the starts stand on low ground, and there is no ore on high
    ground (question 3).
- **Validation before use** (`MapCheck`, pure, in `game/sim/mapgen/`):
  - every start reaches every other by ground, for foot and for tracked units (through ramps
    and bridges);
  - no isolated pocket: a passable cell that the tracked (or foot) class cannot reach from a
    start becomes the blocked terrain around it, unless it holds a start or ore; then the map
    fails;
  - ore balance: the same fields, cells, yields and kinds per side (exact by symmetry), at least
    the preset's safe fields within its ground distance of each start, and the ground distances
    of mirrored fields equal;
  - build space: a buildable rectangle of the preset's size at each start, clear of ramps,
    ramp clearance and cliffs, with the Headquarters' footprint inside;
  - the relief rules of §2, exact symmetry, and the map validating as a `MapDef`.
- **Re-roll:** on a failure the generator tries again, drawing on from the same stream. That is
  deterministic: the attempt count is a pure function of the seed. After `attempts_max`
  (preset data) it builds the preset's fallback recipe, which the quality suite proves valid.
  The attempt count is in the result for the tests and the perf report.
- **Budget:** generation is bounded by a deterministic count of cell visits (pinned per size in
  tests, at most 3 M on 64 x 64 with every re-roll). CI reports the wall time (`mapgen_ms`) with
  the perf report; the target on the reference phone is at most 150 ms typical and 400 ms worst,
  under the loading screen. No timing run in a session.
- **The kit draws any generated layout:** the ground and relief pieces are chosen per cell from
  the cell's neighbourhood, with no per-map bake. Only the look's pieces are packed, once per
  match, the same for every map of that look. The generator's shape rules keep every
  neighbourhood inside the set that has an exact piece. The quality suite counts nearest-piece
  fallbacks and requires 0.

Note (2026-12-15, Michael; the text above stays as accepted): the fallbacks are no longer a
gate. The quality suite and `mapgen-quality.yml` count the nearest-piece fallbacks and report them;
the ROADMAP number is "200 seeds per type and size validate with 0 problems, and the kit fallbacks
are counted and reported".

Note (2026-11-29, P810, ADR 0061 §6; the text above stays as accepted): §7 sets no field rule;
this note amends §12. Every field the generator makes has an even size, so the chequer splits it
into equal oil and lithium halves; the presets' default field becomes 4 x 3 and `MapCheck` refuses
unequal kinds. `MapGen.VERSION` goes to 8 (P694c, #799, took 6 and the rock pockets, #807, take 7). Row P815.
Note (2026-11-30, ADR 0061 §2 amended): the chequer's squares are 2 x 2 cells. A 4 x 3 field
still splits exactly at any position; the sizes 48, 56 and 64 keep every cell's kind under both
symmetries.
Note (2026-12-01, ADR 0061 §2 and §6 amended: one kind per field): a generated field must be
nearer the first start by ADR 0061's summed Manhattan distance as well as by ground distance, and no
other-seat ore may lie within `ore_kind_gap_tiles` (6) of it. `MapCheck` refuses ties, same-seat
mirrors, short gaps and unequal own cells. The odd snap and the kind balance check go.
`MapGen.VERSION` goes from 9 to 10. Row P826.

### Implementation notes (P694, P694b, 2026-11-29)
Features and validation of the generator (§12). One PR; woods and hamlets (P694b) are a separate
commit on the same branch. `MapGen.VERSION` is 4.
- **Output.** `MapGen.Result` gains `ground` (one terrain symbol per cell), `ore_kind` (1 oil,
  2 gas), `starts`, `crossings`, `attempts`, `fallback` and `problems`. `MapCheck.map_of` builds
  the `MapDef`. `Result.water` stays the landform water, without crossings.
- **Entry.** `generate(spec, preset, rng, terrain = null, rules = null)`. With a terrain set it
  makes the features, checks them and re-rolls. Without one it stops at the landforms, as in P693.
- **Starts.** Each start is `start_inset` (3) tiles in from its corner on the anti-diagonal, and
  the two are partners. The buildable square is 5 x 5 (`build_reach` 2): low, buildable, and no
  ramp within the ramp clearance. The 3 x 3 Headquarters fits inside it.
- **Ore.** Fields are 3 x 3 blocks with one free tile all round (so none is in ring 1), placed in
  mirrored pairs, never on the axis. A safe field is within 260 of its own start by ground
  distance and nearer it than the other start; a contested one is out to 520. The distance is the
  tracked class's, the same walk as `ReliefFacts`, from the field's nearest tile. Oil or gas is
  drawn per pair. Only the safe count is a hard check; contested fields are best effort.
- **Crossings.** A bridge (`=`) or a ford (sand) is `bridge_width` rows of river turned into deck,
  from the dry cell before the first wet one to the dry cell after the last, on low ground only.
  The mirror is written with it (a column under the transpose). Twelve row draws each, `crossing_gap`
  apart. Only `map_2` asks for crossings (2 bridges, 1 ford). Lakes get none, and there is no
  gorge stretch.
- **Woods and hamlets.** Three woods squares (scrub) and two hamlets of 2 to 5 houses, on clear low
  grass, away from the start squares and the ore margins. Hamlets are not tied to crossings.
- **Roads: none.** The terrain set has no road symbol (ADR 0053 question 4: decoration).
- **`MapCheck` order.** Grids symmetric, starts reach each other (foot and tracked), pockets, ore
  balance, build space, then `MapDef.validate` (relief rules, ring 1).
- **Pockets.** A passable low cell no start reaches becomes rock, with its mirror. It fails the map
  if it holds ore or a start. A raised pocket (the inside of a plateau its cliffs cut off) stays,
  because rock cannot go on high ground and nothing is placed there.
- **Ore balance.** Every field reachable, the sorted nearest-tile distances of both seats equal,
  and at least `ore_safe` fields within the safe distance of each seat. Symmetry makes it true;
  the check proves it.
- **Re-roll and fallback.** Attempts share one budget. After `attempts_max` (10), or when the budget
  runs out, the fallback is flat dry ground with starts, ore, woods and hamlets, on a budget of its
  own. `attempts` and `fallback` are in the result. (B8, 2026-11-29: until then a budget-out
  returned no map; Highlands 64 at seed 6 spent 2,999,032 visits. It now builds the fallback,
  `attempts` counts the attempts made before it, and `MapGen.VERSION` is 5. The budget's value is
  unchanged: question O-Q2.)
- **Failure rates.** Measured on 120 maps (3 types x both symmetries x 48 and 64 x 10 seeds) on the
  landforms of P693c: 46 passed on the first attempt (38 %), 2 used the fallback (1.7 %), none
  failed, 2.7 attempts on average. The worst case was 2.68 M cell visits against the 3 M budget, so
  there is little headroom left. Starts falling apart is the common failure (raised corners,
  ridges and plateaus wall them off); it is landform tuning, not a feature fix.
- **Pins moved.** The digest, `PINNED_VERSION` 4 and the visit pins (56 x 56, seed 42) moved with the
  merge of P693c's landforms.
- **Left to P695 and P696.** The setup, map code and runner wiring (P695); the kit-fallback count (P696).

### 13. Fixed maps, the catalog, trophies and stats
- **Stay fixed:** `tutorial_basics`, `tutorial_drills`, `controls_test`, `perf_arena`,
  `perf_bases`, the showcase map (a developer route; the first mission maps may start from it),
  and future mission maps.
- **Kestrel Flats, Heron Fords, Curlew Crags** leave the catalog when the generator ships
  (question 8). Their files stay where they are as frozen test fixtures for the AI and sim suites
  that use them (`relief` off, so their straight rock is never shown raised). Moving them would
  break about 30 paths for nothing. P699 lists which of their tests the generator suites now
  cover, and retires those.
- **The catalog's three ids become the three landscape types**, `kestrel_flats`, `map_2`,
  `map_3`. So the trophies' `WIN_GRID` ("a Hard win on each map" now means each landscape
  type), `CareerStats.wins_grid`, the rank unlocks (`map_2` at rank 2, `map_3` at rank 4) and
  every saved progress keep their keys: no save migration. The titles become the landscape
  names (question 9); the trophy text says "landscape".
- The map preview (#727) is keyed by the map code instead of the scenario path, and drawn from
  the generated `MapDef`.

### 14. Player options (what the skirmish screen needs from the generator)
The skirmish screen is parked for a UX redo, so this ADR designs no screen. The generator gives
it:
- the landscape type and the size as inputs;
- **"New map"**: a fresh map seed, and the preview of its map within the budget of §12;
- the **map code** of the current map, to show and share; entering a code is a later step
  (question 13);
- a refusal note for a code of another version.
Until the redo, P698 adds only the minimum to today's map select: the type cards as they are, a
size choice, a "New map" button and the code under the preview.

### 15. Hashes, formats and goldens
- **P681: `STATE_FORMAT` 8, one re-pin under exception 27.** `height` joins `MAP_ARRAYS`, and the
  two new terrains lengthen `terrain_cost` and `terrain_buildable` for every map on the standard
  set. So every map's digest moves, and with it every golden: `golden_hex`, `bases_golden_hex`,
  the frozen-scenario and replay hashes, with no run or rule change. The alternative, feeding
  `height` only when a cell is not low, keeps flat maps' hashes but is a special case in the
  hash walk (Alternatives).
- **P682** (vision) moves no golden: the perf maps have no high cell (asserted).
- **P692** gives `perf_bases` a plateau, a ramp and woods (or adds a relief perf scene), so the
  perf card measures relief: `bases_golden_hex` moves once more under exception 28.
- **The generator** adds new pins (the per-version map digests), not re-pins.
- **The smoke** plays generated maps from P696: its fixed seeds' outcomes change. They are not
  goldens; the PR states it.
- `Replay.FORMAT` 4 (P695). Saved resumes from before P681 are refused by the app version check
  (ADR 0042).

### 16. Tests
- **Headless (gdUnit4):**
  - `MapRelief`: every validation rule on crafted grids, the cliff derivation, ramp directions,
    the diagonal pinch;
  - `WorldLoad`: `height` and the cliff cost on crafted maps; `set_terrain` keeps a cliff at 0;
  - placement: ramp cells and the clearance refused, plateau tops accepted;
  - the vision rule under both implementations (`sim_impls.gd`), with the FOG lockstep test,
    crafted spotter, ramp, air and remove-dead cases, and goldens unchanged on flat maps;
  - the AI on crafted relief and on generated seeds: staging at the ramp foot, the climb as one
    group, ore by ground distance, no stall (`AiStall`) over 30 seeds per type;
  - the view: lift on every height and along ramps; the sort brute force (each lifted rig after
    every top it overlaps, before every low object that overlaps it from in front); the relief
    piece choice tables; the fog states and write bounds; `ground_at` on tops, ramps, cliffs and
    flat ground; no node made after warm-up over 300 frames; relief sprite counts; the page pin;
    the 0-fallback count;
  - the generator: the per-version digests of fixed seeds; **the quality suite**: 200 seeds per
    type and size validate, are exactly symmetric, have no artefacts by the shape rules (no
    1-cell line, hole or pinch, no square ring), give 0 kit fallbacks, stay under the cell-visit
    budget, and count their re-rolls (pinned bound); the map code round-trips; a replay and a
    resume of a generated match reproduce the final hash.
  - Note (2026-12-15, Michael): "give 0 kit fallbacks" above is no longer a gate; the suite
    counts and reports the fallbacks (the note under §12).
- **CI only:** the shader render test (A7), `mapgen_ms` in the perf report, and the seed-sweep
  balance job in GitHub Actions (never in a session).
- **Not headless:** the look (Michael's gates), the frame time (the phone card).

### Implementation notes (P681, 2026-11-28)
Settled while building the sim data; the sections above stand, these make them exact.
- **Levels:** `World.height` uses the numbers of §1 (`LOW` 0, `RAMP` 1, `HIGH` 2, `CLIFF` 3); the
  map file's characters stay `0`, `1`, `r` (§2).
- **A ramp is cut into its plateau.** With the cliff rule of §1, a ramp flush with a plateau's edge
  has cliff cells at both ends of its high side, so nothing walkable meets its top. A valid ramp has
  a walkable `HIGH` cell at its top, and a walkable high group counts as reaching a ramp through any
  4-neighbour. The generator (P693b) cuts ramps in this way.
- **A ramp that fits two directions** (for example 2 x 2 with high cells on two sides) is refused:
  it has no single high side.
- **Start footprints and ring 1:** `MapDef.validate(rules, starts)` takes the start cells as an
  optional argument; `WorldLoad` passes none (a map does not know its starts). The scenario and the
  generator (P693a) pass them. Ring 1 is checked only on a map with relief (`relief` or a non-empty
  `heights`), so the shipped flat maps' rock and ore are not refused.
- **Ramp clearance** (§6) counts steps along the grid axes (|dx| + |dy|); at 1 it is "orthogonally
  next to". A refused site reuses `Placement.Reason.GROUND`. The ghost shows the clearance from
  P685 on, when the snapshot carries `height`; until then the sim refuses the site and the ghost
  does not mark it.
- **The ramp rule ints are World rule scalars** (`ramp_clearance_tiles`, `ramp_width_min`,
  `ramp_width_max`, `ramp_length_max`), so `defs_hash` moved with P681.
- **Terrains:** `bridge` (`=`, passable by every ground class, not buildable) and `house` (`H`,
  blocked) are appended to the standard set. The ground layer counts only the terrains a map uses
  when it decides whether the kit covers it, so the new ids need no art until a map uses them.

### Implementation notes (P685, 2026-11-29)
- **Ramp taps are solved exactly**, per ramp in closed form (`ground_to_px(g) - lift(g) = p`,
  float math in the view, rounded to milli-tiles), not by two fixed-point steps: those only halve
  the error each time.
- **A one-cell ramp that climbs towards the camera (south or east) is a fold**: a line of ground
  points projects to one pixel. Its tap returns the point at half the rise (16 px). The generator's
  2-long ramps avoid it (question 2).
- **A ramp in front of a raised cell wins the tap** (the larger col + row). A tap on a `HIGH`
  cell's face falls back to the cell centre.
- **The raised mask** (`WallCover.cover_bytes`: rock, `HIGH`, `CLIFF`; not ramps) is built even
  for a look without wall pieces, so plateaus always hide low units; rock then does not. Its bytes
  are 255 for plateau cells until P686 gives them fog states.
- `Relief.ramp_list` is built once per match (`WallLayer._sync`); P686 and P687 reuse it. A lifted
  rig is one with `Relief.lift_px > 0` (P687 hides its silhouette and lifts the ghost).
### Implementation notes (P693a, 2026-11-29)
- **Opening and closing use a 3 x 3 kernel**, so a landform left after opening is at least 3 cells
  thick and closing fills gaps up to 2 wide. That is stricter than "at least 2 cells" in §12; the
  shape-rule tests of P694 assert at least 3.
- **Start placement belongs to P694** (features): it places the starts (opposite corners under the
  transpose) and passes them to `MapDef.validate(rules, starts)`.
- **Two players only** for now: `MapGen.problems` refuses any other count; §12 does not yet say
  which symmetry a 3- or 4-player map would use.
- **The transpose partner (x, y) -> (y, x) needs a square map.** Every size is square (48, 56, 64).
- **The map seed is 31 bits:** `DetRng.create(map_seed, DetRandom.STREAM_MAPGEN)` masks it, so
  `MapCode` (P695) caps the seed at 2^31 - 1 rather than let two codes collide.
- **`MapGen.VERSION` covers code and preset data:** a digest test hashes the comment-free text of
  `game/sim/mapgen/*.gd`, `MapGenPresetDef.gd` and `data/mapgen/*.tres`; any change fails until
  the version and its pin move together.
### Implementation notes (P693b, 2026-11-29)
Landforms and the straight ramps of the generator (§12, amendment R8). The row was split at its
size cap: the wide band, the corner wraps, the edge straightening and the share asserts are P693c.
The wide and corner preset fields exist as data and `problems()` checks them; P693b does not use
them yet. `MapGen.VERSION` is 2.
- **Output.** `MapGen.Result` gains `levels` (authored `LOW`, `RAMP`, `HIGH`; cliffs are derived at
  load), `water` (1 only on `LOW` cells) and `ramp_log` (shape, class and width per canonical
  ramp). Building the `MapDef` (rows, terrain, starts) is P694; rock outcrops are not made yet.
- **Landforms.** Plateaus are the blob mask minus water and the start zones, opened with the 3 x 3
  kernel. A raised corner is a `corner_raise` square at (0, 0) and at (size - 1, size - 1), the two
  corners on the symmetry axis. The river is the band |x - y| <= `river_half` plus noise times
  `river_wobble` / 1000 along that axis (the noise read at the axis cell of x + y); it has no
  bridge or ford until P694 and separates the two start corners until then. Lakes are cells with
  noise under `lake_level`, opened to at least 3 thick; ridges are random walks of a 2-wide strip;
  a coast is a plateau beside water, which `derive` makes a cliff into water. The Manhattan zone
  `start_clear` round (0, size - 1) and (size - 1, 0) stays `LOW` and dry for P694's starts.
- **New preset fields** beyond R8's ten, all bounded by `problems()`: `lake_level`, `river_half`,
  `river_wobble`, `corner_raise`, `ridge_count`, `ridge_length`, `start_clear`, `ramp_two_cells` (a
  plateau of at least this many cells gets two ramps, else one) and `ramp_spacing` (the least
  Manhattan distance between a plateau's ramp origins, mirrors included).
- **The plateau unit** is a 4-connected group of derived-`HIGH` cells, and each needs a ramp. A
  plateau no site fits is flattened, with its high neighbours and its mirror; up to 4 passes run,
  and a plateau still without a ramp, or a pinch left over, sets `Result.ok` false so P694's
  re-roll can act.
- **Sites and draws.** Every plateau cell is a candidate top cell in each of the 4 directions.
  Class 0 climbs N or W (screen ne or nw), class 1 E or S; the sort key is the class, then the
  route score (the foot's Manhattan distance to the map centre, nearer first), then the lower
  cell index, so a ramp sits at the low-index end of a straight run. There is no position draw (a
  smallest reading of R8). P693b's only draw is the width, uniform in the narrow band and
  shortened to what fits, never below `ramp_narrow_min`; P693c adds the corner-or-straight and the
  narrow-or-wide draws.
- **The ramp frame**: `ramp_depth` rows cut, two `HIGH` rows behind them and one `HIGH` cell
  flanking each side of all four rows (R8's "one high cell before a corner or another ramp", which
  also keeps the top cell derived-`HIGH`); the foot row is `LOW` and dry. A ramp and its mirror's
  frames share no cell, and placed frames are kept: flattening and pinch mending never change
  them. A pinch of two diagonal `HIGH` cells is mended by lowering one; where a frame keeps both,
  one of the two `LOW` cells is raised instead (dry, not in a start zone).
- `MapRamps.make` aliases the arrays it is given, as GDScript packs do; tests that reuse a grid
  duplicate it. Visits stay at about 50k to 125k on 48 to 64 tiles, far under the 3 M budget.
- **Found for P693c:** in R2's corner the cell diagonally behind the top cell must be `HIGH` even
  when an arm is exactly D + 1 long, or the top becomes a cliff; and a straight ramp cut into a
  placed corner's notch merges two ramps, so P693c keeps a "no cut onto a kept cell" guard with a
  test. Michael's R2 answer (all four corners now) makes the presets' `ramp_corner_climbs` 15 in
  P693c, the s corner as class 2.

### Implementation notes (P693c, 2026-11-29)
The generator's wide and corner ramps (the amendment of 2026-11-29, R1 and R8); `MapGen.VERSION` 3.
- **The draw at a site:** corner or straight (`ramp_corner_percent`), then narrow or wide, then the
  width. The kind is drawn only when both kinds exist in the best class; a corner of a better class
  than any straight (or a straight of a better class) is taken without a draw, so the realised corner
  share sits below the percent.
- **Corners** are depth 2, each arm drawn from `ramp_corner_arm_min` to `ramp_corner_arm_max`; the
  longer arm shrinks a cell at a time until the frame fits (down to the minimum), and the log's width
  is the longer arm. n, e, w and s are classes 0, 1, 1 and 2 (`ramp_corner_climbs` 15 in all three
  presets and the `MapGenPresetDef` default); s is taken only when no class-0 or class-1 site fits.
  Under half-turn symmetry an n corner's mirror is an s corner, so s shapes appear in mirrors although
  s is gated by bit 8. The corner frame includes the diagonal cell (D+1, D+1) behind the top cell as
  HIGH, and that cell is kept.
- **Straightening** is bounded by `ramp_fix` (default 8, `problems()` checks 0..24), deterministic
  and charged to the visit budget. R8's risk 2 named corners only; wide straight ramps straighten too
  (without it the wide shares were 19 / 5 / 3 % against 51 / 25 / 10 %). A narrow-band site still
  needs a cost-0 frame. A CUT onto a kept cell returns -1 in `_cost`. Small HIGH leftovers from
  straightening are cleaned by `unpinch` and the flatten pass.
- **Symmetry:** corners on the axis are refused, as straight ramps were (a frame must be disjoint from
  its mirror).
- **`SCAN_COST` 40** visits per plateau cell and scan is a charge estimate (frames of about 40 cells),
  not a counted visit; the measured maximum is under 270k of the 3M budget.
- **Measured shares** (36 maps a type, sizes 48/56/64): corners 36 / 24 / 11 % against 40 / 25 / 15;
  wide of straight 51 / 25 / 10 % against 70 / 45 / 20; class 0/1/2 121/19/7, 146/13/2, 105/32/1.
  The tests hold corners within 10 points and wide within 25. Wide stays under target because a
  w-wide ramp needs a straight run of w + 2 cells; a tuning point for the generator, R8's numbers
  unchanged.

### Implementation notes (P684, 2026-11-29)
- **The AI's frame.** `PlayerView.map_symmetry` is the World's. `AiMemory.mirror` takes it: the
  point mirror on a half turn map, (column, row) to (row, column) on a transpose map (a map that is
  not square has no transpose and keeps the point mirror). `AiEconomy` gets a reflected frame for
  the seat whose enemy lies to the west: its canonical offset is transposed and then turned by the
  inverse turns of its partner (`T R^k = R^-k T`), so the two bases are exact mirror images.
- **ADR 0033's facing tie rule showed a seat bias and changed** (for transpose maps only). Off the
  diagonals the rule is equivariant under the transpose. On the anti-diagonal, where the starts
  lie, the half turn ties are EAST and WEST, but the transpose of EAST is SOUTH. A refinery on a
  tie at (16, 45) and its transpose earned 6000 and 8000 in 3000 ticks (33 %), and 14000 and 12850
  at (10, 51) (the fixture's first ore layout). `Buildings.facing` takes the map's symmetry: on a
  transpose map the second tie, (-, +), is SOUTH, and the same pairs earn 6000 and 6000, and 14000
  and 14500. Half turn maps
  keep the rule bit for bit, so no golden moves and no exception number is used. No rule can be
  equivariant under both symmetries on the anti-diagonal (a half turn adds 2, the transpose maps
  SOUTH to EAST and WEST to NORTH), hence the parameter. `Buildings.facing` now reads
  `World.map_symmetry`, which the state hash does not cover: two Worlds that differ only in their
  symmetry hash equal and can diverge. The symmetry comes with the map, which the scenario and the
  replay fix, so a replay is unaffected; the generator (P693a) and the map code (P695) must carry
  it.
- **Not mirrored by the transpose:** `Repair._spread` and `Carry`'s unload scan shift a ring by the
  facing in quarter turns, which is exact for a rotation; a transpose reverses the ring's order,
  so those two orders are not mirror images on a transpose map. Flow-field and separation
  tie-breaks are fixed in the world frame, so single runs on a transpose map are noisy by seat
  (the harvest of a refinery off the diagonal differed 6000 to 1500 at (15, 44) with equal
  facings); the seed sweep (P696) averages it. `AiSearch`'s sector picks and `AiIntel`'s scout
  order break ties by sector index, a half turn frame, so the search and scout routes of the two
  seats are not exact mirrors either. None of them changes a building's place.

### Implementation notes (T108, 2026-11-29)
Seat fairness on transpose maps (§8, P684's follow-up). Three tie-breaks were fixed in the world
frame; a half turn keeps them, a transpose reverses a cross product and a ring, so each picked the
non-mirrored option. All three changes apply only when `map_symmetry == SYM_TRANSPOSE`; half-turn
maps, every golden, hash and `defs_hash` are unchanged.
- **Ore scan:** `Harvest._scan` reads the cross side in the transposed frame for a point with
  y > x (the 22 anti-diagonal points of 4032 that picked non-transposed cells now all mirror).
- **Blocked dock or exit:** `Buildings.walks_back` (a building facing EAST or NORTH on a
  transpose map) makes `ProductionSpawn.tile_from` walk its ring counter-clockwise.
- **Coincident pair:** a pair on one point at y > x splits along y, lower id toward -y
  (`Separation.gd` and the native `separation.cpp`, which reads `World.map_symmetry` through the
  checked table: SEPARATION's list 21 → 22 names, the table 115 → 116; a later port row pinning
  those counts bumps them too).
- **Not fixed (seat noise, not bias):** cadences keyed to the row id (`(tick + id) % period` in
  Harvest retry, ore, unload, resume and Movement's line check: the seats' harvesters differ by 2
  ids, so mirror tests neutralise those cadences); the flow-field queue serves the lowest request
  first (seat 2's field lands about a tick later: 9375 vs 9100 at (17,46)); `Repair._spread`,
  `Carry`'s unload ring, `AiSearch`/`AiIntel` sector ties and Dijkstra neighbour order on equal
  costs; `Harvest._choose` breaks equidistant refineries by lowest id.
- **`World.map_symmetry` is not hashed** but now steers the scan, the ring walk and the kernel:
  every world loader (the generator, P695's map code) must carry it.

### Implementation notes (P695a, 2026-11-29)
The generated skirmish's core and sim half; the menus, `MatchSetup.map_spec` and the preview are
P695b.
- **`MapCode`** (`game/core/`): `H56-0000-0334Y`-shaped codes: the type letter (K `kestrel_flats`,
  H `map_2`, C `map_3`) and the size, the seed in 7 Crockford symbols (0 to 2^31 - 1), the generator
  version (one symbol, 0 to 31) and a check symbol (weighted sum mod 32, so one wrong symbol is
  caught), grouped 3-4-5. `decode` gives null for a bad shape, check, letter, size (the type's
  preset sizes) or a seed over the cap; a code of another version parses and `MapGen.problems`
  refuses it.
- **`GeneratedMatch`** (`game/core/`): `scenario_for(template, spec)` runs the generator with
  `DetRng.create(map_seed, STREAM_MAPGEN)` and returns a duplicate of the template with the map, its
  size, the spawns and the camera moved; the cached template is never touched. Owner 1 stands on
  `starts[0]`, owner 2 on `starts[1]`. A building spawn (the Headquarters) is centred on its start;
  any other spawn is moved to the row of the start's 5 x 5 buildable square farthest from the map's
  middle, from the square's left edge, so it is on checked ground and off the 3 x 3 Headquarters.
  The fixed template's offsets are not kept: they ran off the map on a start 3 tiles from a corner.
  A unit block of more than one row, or wider than the square, is refused (none is).
  `world_for(replay)` rebuilds a world from a replay (fixed or generated).
- **`MatchRunner.map_spec`** (null = the fixed scenario, unchanged): `start()` generates before
  `World.from_scenario`; `played_scenario` is the copy the world was made from. A spec that is
  refused leaves the old match whole.
- **`Replay.FORMAT` 4** holds `map_version`, `map_seed`, `map_type`, `map_size`, `map_players` and
  `map_symmetry` beside the scenario path (the template's). A fixed map stores an empty spec.
  `from_bytes` refuses format 3, a half-empty spec and out-of-range fields; another generator
  version is not malformed. `Replay.play` returns `PLAY_DEFS_DIFFER` for a world whose
  `map_symmetry` is not the recorded one, which closes the T108 gap (the symmetry is not hashed).
- **Resume** carries the spec through the replay in the file, not `MatchSetup` (its version and
  dictionary are P695b's). The Restorer sets `runner.map_spec` from `data.replay.map_spec`, refuses a
  spec of another version before anything starts, and refuses a world whose symmetry is not the
  recorded one. P695b may add `MatchSetup.map_spec` and then check it against the replay's.

### Implementation notes (P695b, 2026-11-29)
The menu and setup half of the generated skirmish.
- **`MatchSetup` VERSION 3** has `map_spec` (null: a fixed map). `to_dict` writes `map_spec` as `{version,
  seed, type, size, players}`, empty for none. `from_dict` reads 1, 2 and 3: 1 and 2 have no key (no
  spec); 3 requires it, empty or well formed. Validated in `from_dict`: every field present, seed
  0 to 2^31 - 1, size and players in `Replay`'s ranges, type a plain name with a preset
  (`GeneratedMatch.preset_of`). Not validated there: the generator version and the size against the
  preset, as in `Replay`; the start (`MapSelect`) and the restore (`Restorer`) refuse them through
  `GeneratedMatch.problems`, so a stale file reads as another build's file, not as garbage.
  `apply` sets `runner.map_spec`.
- **Restart** goes through `from_dict(to_dict())`, so the spec is kept and only the match seed is drawn
  again: the same map is played again with fresh in-match randomness (question 12).
- **Resume cross-check.** `ResumeStore` drops a file whose setup spec and replay spec differ, and
  `Restorer.begin` refuses it (ERR_FILE_CORRUPT) before anything starts (`GeneratedMatch.same_spec`).
  The symmetry check of P695a stays.
- **Catalog.** The id of each entry is its landscape type; the scenario of a pairing is the template.
  The spec is `GeneratedMatch.default_spec(id, map_seed)`: this app's generator version and the
  preset's middle size (`sizes[sizes.size() / 2]`, 56). `MapSelect` draws one map seed when it opens
  (the flow's `seed_source`, so outside the sim) and uses it for the preview and for START. The ids,
  so `WIN_GRID`, `CareerStats.wins_grid`, the rank unlocks and the summary's `map_id`, are unchanged;
  a test pins them.
- **Dormant until P698 (lead, 2026-11-29; Michael, O-Q1 A).** The catalog switch is behind one
  flag, `GeneratedMatch.skirmish_enabled`, off by default: with it off `MapSelect` draws no map seed,
  shows today's preview and starts the fixed Kestrel, Heron and Curlew scenarios exactly as before
  (a test pins it). Players see nothing new: the catalog titles, the trophy hints and the help text
  are unchanged, because relief is not drawn yet (`walls_enabled` off), the AI is not tuned for
  generated maps (P697) and the natural outlines (P694c) are not in. **P698 flips the flag** after
  Michael's phone check, and renames the titles to question 9 A's landscape names ("Open Plains",
  "River Valley", "Highlands"), the trophy hints ("landscapes") and the help text. No dev-menu toggle:
  a 15th dev button (grid or level row) breaks the dev menu's no-scroll rule at web_phone_portrait
  (`test_dev_menu_layout`, about 10 dp of room left), so trying a generated skirmish on the preview
  needs another route (lead's call).
- **Preview.** `MapPreview.texture_for_spec(path, spec)` draws the generated map, kept per map code and
  template (the side sets the team colours), at most 12 kept; a refused spec shows the template's
  picture. The code label, the size choice and "New map" are left to P698 (the preview slot has no
  label spot).

### Implementation notes (P682, 2026-11-29)
Settled while building the sight rule; §4 stands, these make it exact.
- **Where the facts live.** `FogGrid` has no map, so it keeps its own copy of the facts the stamp
  reads: `height` (the level per cell, from `World.height`), `raised` (the count of `HIGH` and
  `CLIFF` cells; 0 takes the old path) and `mask_flies` (one byte per mask). `configure` takes the
  levels as an optional fourth argument (`WorldLoad` passes `world.height`; one that is not
  `cols * rows` long is a flat map). The flies byte is appended by `add_mask(sight, flies)`, not
  built in `configure`: the masks are added after it, by `WorldLoad.stamp_fog`, one per type from
  `type_move_class == AIR`; the pad mask never flies. The kernel reads the three from the FOG
  helper (`FOG.raised`, `FOG.mask_flies`, `FOG.height` in the checked table), not from the World,
  so a grid under test carries its own relief. `copy_into` duplicates them for the snapshot.
- **The rule in one line.** A stamp or unstamp from a viewer cell of height `LOW` whose mask does
  not fly skips every `HIGH` and `CLIFF` cell of its disc: no count, no `explored` byte, no flip,
  no dirty entry. The walk and `stats[FOG_CELLS]` (`_covered`, the kernel's `covered`) still count
  the skipped cells, so the stat is the same on a flat and a relief map (asserted).
- **Symmetry.** The viewer's cell is the one passed to the stamp, so a restamp (new cell stamped,
  old cell unstamped) and a death (`Removal`, the stamped cell) each use the cell and mask they
  stamped with; heights and `mask_flies` never change in a match.
- **Reveals.** `FogGrid.reveal` (the satellite sweep) adds to every cell, so it already reveals
  every height; no strike code stamps the fog, so nothing else needed a change.
- **View (for P685 on).** `FogLayer` and the minimap read `fog.visible`, so a plateau cell that no
  spotter sees draws as fog to a player on low ground, also next to its own units; the view
  decides how that looks.
- **Cost.** One byte read per cell walked, only for a low non-flying viewer on a map with a raised
  cell. The snapshot copy adds one byte per cell to each `copy_into`.

### Implementation notes (P686, 2026-11-29)
- **What draws:** `WallLayer` puts every drawn cell in the A4 row nodes: rock as before; with
  `MapDef.relief` also each `HIGH` cell (its base and blend piece, 32 px up, no face and no rim: its
  neighbours are never low) and each `CLIFF` cell (crest top of its own terrain, the rock face on a
  front edge whose neighbour is not raised, the crest rim on each back edge). Ramps count as raised
  for the faces and draw nothing until P686b. `_solid` (rock, high, cliff, ramp) feeds the face and
  rim tables, `_drawn` the states. Rock stays drawn by `walls_enabled` alone; `is_wall` is still rock.
- **Foam** is `GroundLayer`'s `Foam` layer, in the tree only on a map with `relief`: the water cell
  whose ne or nw neighbour (or only the diagonal n) is `CLIFF`, over its shore piece. `GroundAtlas`
  puts the four foam pieces on the kit page.
- **Pieces vary in size.** The band holds each image at its own size; a sprite's offset is
  `WallKit.origin(key, size)`: a rim has the wall origin, any other piece x at its middle and y 32
  above its bottom. A key the band lacks draws nothing.
- **Relief keys** (`WallKit.relief_keys`): crest tops and rims, and base and blend pieces of the
  plateau terrains (grass, sand, scrub). A look takes them from its own kit only when that kit has
  all of them, else from the standard kit's (`WallLayer.relief_kit_for`). A look whose kit lacks
  the rock wall pieces still draws no wall at all, relief included: a gap until a look ships a kit.
- **Band:** `IsoAtlas.wall_band` packs tallest first (height descending, then the band key), cap
  `WALL_BAND_ROWS_MAX` 640; over it `build` reports an error and bakes no band. The standard kit
  takes 468 rows (132 images), the cross-faction page about 3,224 of 3,584.
- **Fog:** the plateau mask bytes follow the three states like rock's (0 hidden, 255 lit or dim).

### Implementation notes (P686b, 2026-11-29)
Ramps drawn in the sorted world (§8, the amendment's R5 and R6); `RampKit` holds the piece tables.
- **Straight cells** take `rock/ramp/<way>_<span>_<col>` (way: N ne, E se, S sw, W nw). The span is
  low or high by the row along the axis (`k*2 < length` is low), whole for a one-cell ramp. The cheek
  goes on the max lateral end for low and the min lateral end for high and whole (P688's cheek
  notes): at most two cheeks a ramp, one per span row.
- **Corner square:** `rock/ramp_corner/<climb>_<part>` by position, u and v the cells from the outer
  edge along the N/S and E/W arm (outer u=0,v=0; inner both above 0; side u=0,v>0 named by the N/S
  arm, ne or sw; side u>0,v=0 by the E/W arm, se or nw). An **arm cell** takes the arm's straight key,
  its span by k along the arm and the arm's depth across its own axis; a cheek only where its lateral
  coordinate is the box's far end, never on the corner square's side.
- **Fallback:** a missing piece draws the arm's plain straight piece of the cell's band (the N/S arm
  for a square cell) and counts one (`WallLayer.ramp_fallbacks()`); a depth other than 2 wants `&""`
  and falls back; with no plain piece either the cell draws nothing and still counts. The deliberate
  se/sw `whole_plain` gap draws nothing and is not counted. The standard kit has no corner art yet,
  so the sandbox counts 16 (one per corner-square cell) until P688c.
- **Draw and mask:** ramp cells are `DRAWN_RAMP` 4, drawn at the ground centre with no lift (the rise
  is inside the piece), with the three fog states; `_set_state` writes no silhouette mask for them
  (A7: ramps are not in the raised mask). A ramp the view does not lift (`ramp_index` -1) draws
  nothing. `GroundLayer` still draws each cell's flat tile under ramps and plateaus.
- **Ramp index:** `_ramp_index` sits beside `_ramps`, rebuilt only on a new match or a changed height
  layer; `ramp_index()` hands it out as `by_cell`. P687's `ReliefField` is set in the same rebuild.
- **Band:** `WallKit.relief_keys` adds rock's `ramp` and `ramp_corner` pieces the kit has. The
  standard band is 468 rows without ramps and 608 with the 22 straight pieces (608 + 2756 = 3364 on
  the cross-faction page). **R5-sized corner pieces (128x104 and 128x136, 16 keys) make the band 716
  rows, over today's 640 cap** (R5's estimate of about 612 left out the lifted base and blend pieces
  already in the band; tallest-first packing is near the area bound). P689b raises the cap to 768
  with its page-fit test; P688c keeps its corner canvases trimmed, and the props of P689b are
  measured against the same 768. Test fixtures use 16x16 corner images; `WallKit.origin` for R5's
  sizes is pinned separately.
- **Sandbox:** `walls_sandbox` is 32x38: plateau A a 3-wide ramp climbing N, B a 3-across ramp
  climbing W, C an 8-wide climbing S and a 2-wide climbing E, D corners n, e, w and s.

### Implementation notes (P689b, 2026-11-29)
Props in the view (sections 7, 9 and 10); `PropKit` holds the piece rules, pure and hashed.
- **Trees:** a woods (`scrub`) cell has 1 to 3 trees (`scrub/tree/<n>`), each at a hashed offset of
  at most 0.3 tile per axis (`TREE_SPREAD`); a tree of an edge cell that leans toward a neighbour
  that is not woods leans up to 0.25 tile further (`TREE_SPILL`), so a wood's edge is ragged. Drawn
  back to front. The ADR's "some cells undergrowth only" is left out: every woods cell has a tree.
- **Houses:** one hashed `house/ruin/<n>` per house cell, at its centre. A house cell's ground is
  grass's (base and blends, flat and lifted), and its neighbours read it as grass
  (`PropKit.ground_of`).
- **Sorted props** are sprites of the relief band in `WallLayer`'s row nodes, after the cell's own
  pieces, origin (w / 2, h - 40) (`WallKit.PROP_FOOT`). A low woods or house cell is `DRAWN_PROP`
  5: props only, not solid for the faces and rims, and outside the raised mask (A7: a prop hides no
  unit). On a `HIGH` or `CLIFF` cell they stand 32 px up; a ramp cell has none (no tree on a slope).
  The three fog states as every relief piece. `prop_count()` counts them.
- **Gap:** the props draw only where `walls_enabled` is on (the band is loaded only then), so the
  main scene shows no trees or houses until P691 turns it on; bridges draw everywhere, but no
  shipped map has a bridge cell yet. So the `terrain-props` help entry ("Woods, houses and
  bridges") waits for P691 (or the first map with a bridge), and players read only about what they
  can see (lead, 2026-11-29).
- **Bridges:** `GroundLayer` has two more kit layers, `Pier` under `Deck`, over `Edge`, on every map
  (empty without a bridge). A bridge cell's ground is water's and its water neighbours read it as
  water, so no shore turns toward the deck. A bridge is a 4-connected run of bridge cells; its axis
  is the one whose sides meet more water outside it (`ne_sw` on a tie); a cell on a side takes that
  side's rail and, with water beyond, that side's pier (no end pieces). A 1-wide run takes the first
  side's rail only. One variant per whole bridge by the hash of its first cell (lowest index): bare
  mask wood, `_1` stone; a missing `_1` key takes the bare one. Write bound: each bridge cell's deck
  and pier once per match, then only when a changed cell is a bridge or next to one.
- **Band:** `WALL_BAND_ROWS_MAX` is 768. The standard band packs tallest first in **608 rows** for
  the 88 relief pieces and **764 rows** with the 10 props, lit and dim; with the cross-faction page's 2,756 frame rows that
  is 3,520 of 3,584 at scale 1.0 (`test_props.gd` pins both). The band includes the plateau
  terrains' base and blend pieces (drawn lifted), so P689a's 628, which counted only the wall-kind
  pieces, undercounts it.
  **So P688c's corner pieces do not fit:** 4 rows are left, and the 16 corner keys need a trim,
  a smaller prop set or a new page lever before they land.

### Implementation notes (P687, 2026-11-29)
Objects on relief in the view (§9). On a map without relief every lift is 0 and every view suite is
unchanged.
- **Where the relief lives.** `ReliefField` (height, cols, the ramp list and P685b's per-cell
  `ramp_index`) is built once per match by `WallLayer._sync` and handed to `WorldSort.relief`; it is
  empty when `walls_enabled` is off or the map has no relief. Lookups go through
  `Relief.lift_px(..., by_cell)`, O(1) and free of allocation.
- **The sort key.** §9's "ground y plus lift plus pad" is read as the offset from the drawn point to
  the sort point: a lifted rig's node sits at the ground point plus `pad_px(lift)`, and its sprites,
  ring and marker sit `sort_px(lift)` above the node (applied as a delta when the lift changes).
  Buildings, bars (`HealthBarLayer`), remembered buildings (`GhostMemoryLayer`) and the placement
  ghost (`GhostLayer`) follow the same rule; taps and placement go through `ground_at` (P685).
- **Shadow and ring of a lifted rig** are drawn in the sorted world (z 0 of the rig) with their own
  textures, so they lie on the plateau top. **The ADR's "the shadow frame is already on
  `PAGE_SORTED`" does not hold in code**: the shadow is on `PAGE_UNSORTED` (`UNSORTED_PARTS`) and the
  ring is its own texture, so a lifted rig breaks the sorted batch until **P687c** packs both on
  `PAGE_SORTED` (IsoAtlas, `WorldSort.bake`, `RingSize`).
- **The pad.** With `SORT_PAD_PX` 8, a rig in the back of its cell (more than 8 px behind the cell
  centre) can have at most 8 px of its feet drawn under its own cell's top; `test_lifted_sort`
  asserts that bound. A pad of 16 removes it and still sorts a plateau rig before low objects one
  cell or more nearer; P687c takes it with the batch fix. Rig-against-rig order is exact for pairs at
  least 1000 milli of depth apart; closer overlapping pairs may swap by the pad.
- **A lifted building's shadow** is a child of its node (not the decal layer) and stays there; the
  relief is set once per match, so a building never goes from lifted to flat within one.
- **Left to P687b:** collapse effects and craters on high ground (`BuildingCollapse` places them at
  the node's sort point), projectiles and effects, decal strips, and flyers (`AirLayer`).

### Implementation notes (P687c, 2026-11-29)
The pad of 16 (§9, split from P687). The ring stays as P687 left it, and the shadows wait for
**P687d** (below).
- **The selection marker's batch fix moves to the marker row.** Michael wants a new unit marker in
  place of the selection ring (his idea: the buildings' brackets). Whichever marker he picks is
  packed on `PAGE_SORTED` in its own row, so P687c packs no ring. Until then a lifted rig's ring
  still draws from its own texture in the sort and breaks the batch, as the P687 notes say. A
  measurement for the marker row: the ring (168 x 96) costs +1 row packed as a frame slot among the
  sheets' frames, and 0 rows packed into the standard kit's band (468 rows either way, because it
  fills a shelf the 136 px pieces leave). Its SVG is an imported texture that an export does not
  ship raw, so a bake takes the texture's image, not the SVG text.
- **Page fit at scale 1.0.** The cross-faction page's frames are 2756 rows (`planned_page`, the
  committed sheets and the neutral one, the budget suite's `TODAY_CROSS`). With P689b's 768-row band
  that is 3524, inside the 3584 budget. `tests/view/test_page_classes.gd` now pins the page per match class instead (P743: 2768 with the select sheet, and the lit-only band of 368 rows). Nothing on
  the page changed, and no atlas or golden hash moved.
- **The pad.** `SORT_PAD_PX` is 16 (48 px in all on a plateau). The P687 bound of "8 px of feet under
  its own cell's top" is gone: `test_lifted_sort` asserts that a plateau rig sorts after every top
  it overlaps. Rig pairs at least 1000 milli of depth apart still sort exactly. A plateau rig and a
  low rig exactly one cell nearer have equal keys, but they never overlap, because the plateau rig
  is drawn 32 px up.
- **The shadows (P687d's starting point; the P687d notes below replace its figures).** A lifted
  rig's shadow is still drawn from `PAGE_UNSORTED` inside the sort, so it breaks the sorted batch. A lifted building's shadow, a
  child of its node, does too. Shadows have no frame boxes (`IsoSheetDef.has_boxes` excludes them),
  so a sorted copy is trimmed to its alpha box. The 18 ground sheets have 240 shadow frames: 16
  directions on vehicles, 8 on squads. Untrimmed, they take 1490 rows packed alone; trimmed, 985.
  The cross-faction page with the shadows packed among its frames, plus a 768-row band. The
  figures are a recount that puts today's frames at 2745 rows, against `planned_page`'s 2756, so
  read them as about 11 rows low:

  | Shadow factor | Directions | Frames | With the 768 band |
  |---|---|---|---|
  | none (frames today, recount) | - | 2745 | 3513 |
  | 1.0 | 16 | 3659 | 4427 (over 4096) |
  | 1.0 | 8 | 3205 | 3973 |
  | 0.75 | 16 | 3252 | 4020 |
  | 0.625 | 16 | 3109 | 3877 |
  | 0.5 | 16 | 2988 | 3756 |
  | 0.5 | 8 | 2881 | 3649 |

  The mirror pages have about 1200 rows more room and fit in every row of the table.
  **Recommendation:** relief maps only, part factor 0.5, all 16 directions (3756 rows, under ADR
  0036 section 15's 3840 page-1 exception, over the 3584 budget). Shadows are soft, and a sprite is
  sized by its texels as the damage patches are. **Fallbacks:** 0.5 with 8 directions (3649), or
  one generic blob per size class (about +0 rows). This needs the budget exception, which is a
  perf call: **P687d: lifted shadows on `PAGE_SORTED`, decided after P692 measures the draw calls
  on the showcase.**

### Implementation notes (P687e, 2026-12-08)
The lifted buildings' shadows on `PAGE_SORTED`, as one soft blob per footprint (Michael chose it on
2026-12-08, after s10's proof: "bygninger blød klat").
- **The blobs.** A build with a band (relief maps) adds three frames to `PAGE_SORTED`, one per
  footprint (1, 2, 3), at `SORTED_SHADOW_FACTOR` 0.375: `IsoAtlas.BLOB_ART`, part `SORTED_SHADOW`,
  direction the footprint. Each blob is the mean of the shadows of the match's grounded buildings
  of that footprint, aligned at their origins, with its peak lifted to theirs (`ShadowBlob.image`).
  So it has the class's size, place and darkness, but no one building's shape. A blob is made in
  memory at the bake, shared by every player's slot. A flat map's bake has no band, so no blob.
  A blob depends only on its shadow files, so it is made once per process and kept
  (`IsoAtlas._blobs`): a page plan or a later bake reuses it.
- **The view.** A lifted building's shadow (its node's child, `BuildingLayer._lift_entry`) shows
  its footprint's blob (`BuildingLayer._dress_blob`), so it keeps the sorted batch. A building on low ground
  keeps its own unsorted shadow, and a build without blobs leaves a lifted building's own shadow.
  A building drawn as a Marker (its owner's art lacks the sheet) gets no blob.
  The long cast tails of tall parts (windmills, gun barrels, chimneys) go with the blob: accepted.
- **Draw calls (the proof's frame on the Highland showcase, six lifted buildings; no timing).** 37
  before, 25 with the blobs: about 2 calls per lifted building, as for the rigs.
- **Page fit, after P647b's re-pin.** The relief pages on the standard kit are cross 3239, Derrick
  mirror 3126 and Lumen mirror 3194 (3226, 3117 and 3189 without blobs). The kit rooms are 773, 886,
  818, and 698 for the every-sheet mission class (786, 895, 823 and 704 before). All are over
  P744's floor of 532 (band 468 plus 64), and every shipped mission is too. The captives' mission
  page is 3293 rows (3287). Over a relief page's bound of frames + band the most is 39 (cross),
  under `SORTED_SHADOWS_OVER_BOUND` 48.

### Implementation notes (P687d, 2026-12-08)
The lifted rigs' shadows on `PAGE_SORTED`. This replaces the starting point in the P687c notes:
its figures (2756 frames plus a 768-row band, factor 0.5 with 16 directions) are stale.
- **Today's page.** The cross class (Kestrel Flats' cross pair, which the showcase's page
  matches) has 2978 rows of frames, and 3314 with the standard kit's 468-row lit band in one layout.
  The mirrors have 3016 and 2855 rows (3385 and 3323 with the band). The effective budget is 3544,
  which is `PageBudget.ROWS` 3584 minus `OTHER_TRIADS_ROWS` 40.
- **Draw calls (measured on the perf arena, not a timing).** The showcase lifts no rig shadow at
  match start (6 calls), so the gain there is 0. The bases arena is about 15 calls. In a forced case
  (every cell high, 130 lifted rigs) the calls fell from 279 to 16, so each lifted rig whose shadow
  breaks the batch costs about 2 calls. About 30 lifted rigs would reach the arena's
  `draw_calls_max` 60.
- **The choice: part factor 0.375, 8 directions.** The copy (`IsoAtlas.SORTED_SHADOW`) is each
  ground rig's shadow: vehicles and squads, not buildings or flyers. It uses every second of a
  vehicle's 16 directions and all 8 of a squad's, at `SORTED_SHADOW_FACTOR` 0.375 of the bake scale.
  It is trimmed to its drawn box, because shadows have no boxes in their sheets: `shadow_box` takes
  the used rect of a raster at 1.0, once per file. It is baked only when the build has a band, so a
  flat map's pages do not change. Relief pages on the standard kit, with the copy:

  | Factor (8 directions) | Cross | Derrick mirror | Lumen mirror | Cross, crags look | Every-sheet mission |
  |---|---|---|---|---|---|
  | none | 3314 | 3385 | 3323 | about 3350 | 3425 |
  | 0.5 | 3499 | 3476 | 3421 | 3534 | 3582 (over) |
  | 0.4375 | 3444 | 3463 | 3386 | 3483 | 3555 (over) |
  | 0.375 | 3422 | 3448 | 3367 | 3460 | 3507 |

  At 0.5 the cross on the standard kit fits, but the crags look leaves 10 rows and the every-sheet
  mission class is over the budget. So 0.375 stays inside the normal budget, with no exception
  (lead, 2026-12-08). A shadow is a soft blob, and 0.375 is 0.75 texel per screen px at zoom 1.
  The worst shipped mission page is 3448 rows (c1m1).
- **The view.** `RigShadow.show` draws a lifted rig's shadow from the copy, in the nearest of the 8
  directions, so the sorted batch holds. A low rig keeps the unsorted shadow in all 16 directions.
  The sprite is dressed again (scale and offset of its part) only when its page changes. A build
  without the copy (no band) keeps the unsorted shadow on a lifted rig, as before.
- **The kit room (P744).** With the copy, the every-sheet mission class has a kit room of 505,
  under P744's floor of 532 (band plus 64). That class is no shipped mission, so only it is held to
  its measured room. Every shipped mission is held to the floor in `test_page_classes`.
- **Left to P687e (built, see its notes):** a lifted building's shadow still breaks the batch. The
  options are one blob per size class, or ADR 0036 §15's 3840 exception for a sorted copy.

### Implementation notes (P681b, 2026-11-29)
The sim side of the wider and corner ramps (the amendment of 2026-11-29, R1 and R3); `derive`,
`World.height` and pathfinding are unchanged, so no golden moves (only `defs_hash`, with the new
rule int).
- **The ramp list.** `MapRelief.RAMP_STRIDE` is 7: column, row, width, height, `dir`, `shape` and
  `depth`. `shape` is `SHAPE_NONE` 0, `SHAPE_STRAIGHT` 1 (a filled rectangle) or `SHAPE_CORNER` 2
  (its box minus exactly one corner rectangle, the notch). A straight ramp's `depth` is its length;
  a corner's is the thickness of its two bands, or 0 when they differ (a reader takes 0 as "no
  valid corner"). A corner's `dir` (`CORNER_NW` 4 to `CORNER_SW` 7) is set only when the notch is
  all `HIGH` and the cells beyond the two outer sides and the outer diagonal are inside the map and
  `LOW`; otherwise `DIR_NONE`. `Relief.ramp_at` counts straight ramps only, so a corner draws flat
  until P685b.
- **Rules.** `ramp_width_max` is 8 (R1's recommended answer; 6 is a one-line data change) and the
  new `ramp_corner_depth_min` is 2. A corner is `ramp_corner_depth_min` to `ramp_length_max` deep
  and each arm `maxi(ramp_width_min, depth + 1)` to `ramp_width_max` long. The `depth + 1` side
  never binds (an arm is the depth plus the notch); only a raised `ramp_width_min` does.
- **Blocked ground** is checked on the RAMP cells only: a corner's notch is plateau, so a house on
  a notch cell does not refuse the ramp. Straight ramps are unchanged (every box cell is RAMP).
- **The corner's top** is the notch cell diagonally next to the corner square's inner cell; it must
  be `HIGH` after `derive` (not `CLIFF`) and walkable on foot.
- **Messages.** A box minus one corner that fails a corner check (an uncut notch, unequal bands, a
  bare 3-cell L) is a corner and gets a corner message, not "not a filled rectangle": "is a corner
  that is not cut into a plateau", "is a corner whose two bands differ in depth", "is a corner N
  deep, expected A to B", "has a corner arm N long, expected A to B". A concave or hook notch also
  reports the plateau's "has no ramp", so a refusal can list more than one problem.
- **Pins.** The new rule int moves the rule-field count to 55 and the World int-property count to
  79; about seven test files pin them, and every later row that adds a rule int bumps them too.

### Implementation notes (P687b, 2026-11-29)
Projectiles, effects, craters and flyers on relief (§9). On a map without relief every lift is 0
and every view suite is unchanged; each layer skips the new code when `WorldSort.relief` is flat.
- **Projectiles: glided, not launch-to-target.** §9 asks for the lift interpolated between launch
  and target, but the snapshot carries no aim point (`proj_aim_*` stay in the World). So
  `ProjectileLayer` lifts a shell by `ReliefField.lift_between` of its interpolated ground point
  and glides it: from frame to frame the drawn lift moves towards that by at most the screen
  distance the shell travelled (per slot, in packed arrays that grow with the slots only). On a
  ramp it follows the ground exactly (the slope is under the travel); over a cliff edge it sinks or
  climbs at 45 degrees and never jumps. A shell fired up a cliff can cross the face before it is
  lifted; the impact puff then stands on the top. A slot reused by another id starts at its own
  ground lift.
- **Effects** (`EffectsLayer`): every point (flash, both tracer ends, a clipped end, puff, burst,
  fade, mine blast, rupture) is lifted by the lift of its own ground point, so a tracer from a
  plateau to the low ground slopes and the flash on it follows.
- **Craters on high ground** lie in the sorted world: `DecalLayer.add_crater(at, r, lift, world)`
  puts a lifted one in a y-sorted `LiftedCraters` node under `WorldSort`, drawn at `at` (the top)
  and sorted at the flat front of its ground circle plus half a diamond and the pad, so it draws
  after every top it covers. **Deviation from §9's "one strip per diagonal row":** a crater is one
  sprite, not split per row; it can draw over the feet of a unit standing on its back half. Clipping
  per row needs a polygon or a shader; left for when the art shows it matters. A building's lifted
  crater is laid by `BuildingCollapse` when the node is freed (`Entry.crater_milli`), not at the
  DIED, so it is not drawn over the sinking picture; on low ground it is laid at the DIED as before.
  The collapse puffs and the crater smoke start at the drawn point (`node.position + shift`).
- **Decal strips:** the view has no track marks today; the only other ground ring, `GroundFx`'s
  dust (one `_draw` at z 3), is not lifted: on a plateau it lies under the tops. It needs its own
  sorted node, with the strips above.
- **Flyers** (`AirLayer`): the rig node stands at the ground lift under the flyer, so its shadow
  (y 0, z 19) and its ring (z 19) lie on the plateau top; the hull glides to the new lift by the
  frame's travel or at least `GLIDE_MIN_PX_PER_S` (64), so it does not jump at a cliff edge and a
  hovering flyer settles. `tap_point` and `fill_pick_snapshot` read the glided hull. A rock wall
  cell still lifts the shadow 32 px when the ground lift is 0 (A9).

### Implementation notes (P683, 2026-11-29)
The AI's relief awareness (§11, amendment R7), first half. The scout's ramp tops and `AiUnseen`'s
climb follow as P683b (split to keep the row under its size cap). On a map with no `HIGH` cell
nothing here runs, and AI behaviour is bit for bit as before.
- **Where the facts live.** A `PlayerView` lives one think, so it cannot hold a once-computed walk.
  `ReliefFacts` (game/sim: packed arrays and ints, no World) is built by
  `PlayerView.relief_facts(home_cell)` from the view's own copies (the height and terrain of its
  placement input and a new `_terrain_cost` copy). `OpponentAi.think` builds it once, at the first
  think that sees an own Headquarters, from the lowest-id Headquarters' centre tile, into
  `AiMemory.relief`; every manager asks `memory.relief_on()` first. `test_ai_determinism` compares
  the facts by their arrays.
- **Ground distance.** Dijkstra over the tracked move class, 8 neighbours, 10 per straight step and
  14 per diagonal that does not cut a blocked corner. A cell is walkable when its tracked terrain
  cost is above 0 and it is not `CLIFF`; buildings are ignored.
- **Plateaus** are 4-connected groups of `HIGH` and `CLIFF` cells; the ramp list reads cliffs as
  high, as `Relief.ramp_list` does.
- **Mouths** (R7). A straight ramp's top is the walkable `HIGH` cell nearest the middle of its high
  side, searched outward, lower index first. A corner's arm foot is the low cell beyond its outer
  side at the middle of the arm's own cells, with the top on the notch side; the nose's top is T,
  and the nose mouth is dropped when T is not walkable `HIGH`. A ramp with no direction, a corner of
  depth 0 or a mouth whose foot is unreachable gets no mouth.
- **Tie rule** (beyond R7): ground distance, then the squared straight distance from the
  Headquarters, then the lower foot cell. R7's "lower foot cell" alone would add a seat bias under
  either symmetry (cell order is not mirror-invariant); a test checks that transposed homes pick
  transposed mouths.
- **Army staging.** A wave whose target stands on a plateau other than the Headquarters' own goes
  to the foot of that plateau's best mouth, and climbs, ordered as one group, once every wave unit
  is idle and the wave's goal is that foot. No radius or timeout is added (no new number);
  `AiStall` still forces the climb after its window. With no mouth, or on the home plateau, the
  wave goes straight to the target. `AiMemory.wave_stage` and `wave_climbed` reset at a launch and
  a disband; a target that moves to another plateau stages again at that plateau's mouth.
- **Economy.** The only ranking found is `_orient`'s nearest-ore pick: on relief it uses the ground
  distance, skips unreachable ore and keeps the canonical-frame tie-break. There is no expansion
  code to change.
- **No map ids.** `tests/project/test_ai_no_map_ids.gd` scans every `game/ai/*.gd`, comments
  included, for catalog ids, `data/maps` and `data/mapgen` names, skirmish scenario names and map
  words; one comment in `AiStall` was reworded.

### Implementation notes (P683b, 2026-11-29)
The AI climbs after an unseen hit from high ground, and its scout visits ramp tops (§11).
- **Climb (`AiUnseen._climb`):** fires only when the hit unit stands on LOW ground and a raised cell of
  a plateau lies within the unit's own weapon reach (`plateau_near` with the reach rounded up to
  tiles); the squad goes to the best mouth's top tile. Units on a ramp or high ground, flat maps and
  plateaus with no mouth fall through to the plain shift. Only the squad shift climbs, and only the
  hit unit's row picks the plateau, so with several hit units the first decides.
- **Scout (`AiIntel._next_top`):** before the sector waypoints, the nearest unexplored ramp top (by
  squared tile distance from the scout, the lower ramp on a tie). `AiMemory.top_picked[ramp]` keeps
  the tick of the pick (sized lazily to `ramp_count()`); a ramp is skipped while its pick is at or
  after `scout_trip_tick`, so each top is picked once a trip. A top counts as visited once
  `is_explored` (a unit on a ramp or above sees up). A leg `_go` refuses marks nothing and does not
  advance `scout_waypoint`, so it retries on the next think.
- Flat maps are unchanged: both paths are guarded by `memory.relief_on()`.
- Not measured in a session: balance and the `WATCH ai think` p95 (`_next_top` loops over ramps only
  while the scout picks a waypoint); CI's perf report covers the p95.

### Implementation notes (P685b, 2026-11-29)
The view side of corner ramps (amendment R4). Straight ramps draw and lift bit for bit as before.
- **The index.** `Relief.ramp_index(ramps, cols, rows)` gives the ramp number per cell (-1 none),
  built once per match beside `ramp_list`. `ramp_at` and `lift_px` take it as optional trailing
  arguments (`by_cell`, and `cols` on `ramp_at`); without it they test the boxes and leave each
  corner's notch out. `WallLayer` and `WallCover` are not edited: they call only `ramp_list` and
  `ramp_under`, and `ramp_under` handles corners itself. P686b and P687 hold the index beside the
  ramp list and pass it, so `lift_px` is O(1) per rig.
- **Which ramps lift.** A straight ramp with a direction, and a corner with `dir` 4 to 7 and a
  depth above 0. Anything else, a depth-0 corner included, is flat: index -1, lift 0, no tap.
- **`MapRelief.corner_arms(corner)`** returns `Vector2i(the N or S arm, the E or W arm)`
  (`CORNER_NW` gives N and W), and both `DIR_NONE` outside 4 to 7.
- **The lift** is R4's formula with the existing integer square root `FixedMath.isqrt` (game/sim)
  at whole milli-tiles, so the pins 0, 6, 20 and 32 at D = 2000 are exact. Continuity across a
  shared edge is tested as lift one milli-tile inside against on the edge differing by at most 1 px,
  since `lift_px` floors to whole px. For the NE, SE and SW corners the inner corner point lies on
  the notch rim, a HIGH cell, so it reads 32 by the plateau rule; the cone itself reaches 32 there
  and the NW case pins it exactly.
- **Taps.** An arm's own cells use P685's closed form with that arm's direction and length D
  (`_solve` became `_solve_axis(dir, length, reference, p)`); a result is accepted when it lies
  within 2 milli-tiles of the arm (under 0.03 px at the seam). The corner square bisects the cone
  on the constant-screen-x line: 12 steps over x + y, clipped to the square, evaluating the lift at
  1/64 milli-tile. At whole milli-tiles the tap error reached about 3 milli-tiles, because screen y
  moves only about 0.0047 px per milli-tile there; at 1/64 it is about 0.05. The solver inverts the
  continuous surface, not the floored `lift_px`. The front-most ramp still wins.
- **All four corners** (n, e, w and s) lift, index and tap; the tests cover each.

## Consequences
- High ground becomes a real tactic (sight, chokes at ramps), with no new number to balance at
  first.
- Every skirmish is a new map. Replays, resumes and map codes stay small (a spec), but each
  generator change invalidates old codes and replays.
- The movement code and four of the five kernels are untouched. Only FOG changes in both twins.
- The view's sorted world carries several thousand static pieces more on large relief maps. The
  page budget is the tightest number in this ADR.
- The three hand-made maps are no longer played. Their ids live on as landscape types, so no
  progress is lost.
- About 25 PRs (rows P681-P699 with splits) before the feature reaches players. It is player
  visible only at P698. ROADMAP gets a Phase 5 row (question 16).
- The AI gets relief awareness that also makes it better on any future mission map.

## Alternatives considered
- **Cliffs as edges between cells** (per-edge passability). Rejected: it changes FLOW, INTEGRATE,
  SEPARATION and the line checks in both twins, and the separation push across an edge. The
  cliff band costs one cell of plateau rim and no movement code.
- **Three or more levels.** Rejected: a 64 px raise covers ring 2, so the exact silhouette test
  and the per-diagonal sort fail, and readability on a phone suffers.
- **New symbols in `rows` for high variants of each terrain** (`,` for high grass). Rejected: it
  doubles the terrain set and makes the rows unreadable. A second layer keeps both readable.
- **The cliff band on the low side** (the cliff foot blocked). Rejected: a visible strip of low
  ground where no unit can walk, under every face.
- **Plateau tops in a lifted tile layer under the sorted world**, with a second fog image.
  Rejected for now: low objects behind a back rim and the crest's fog states need sorted pieces
  anyway, so it adds a second mechanism. It stays the lever if the sprite count is too high.
- **A pre-generated pool of maps** made by a tool and committed. Rejected: not new every time,
  and the pool needs QA per map. The quality suite tests the generator instead.
- **Keeping every old generator version** for old replays and codes. Rejected for now (question
  11): it freezes code forever for a feature (shared codes across versions) with no user yet.
- **Feeding `height` into the hash only when a cell is high**, to keep flat maps' goldens.
  Rejected: a special case in the hash walk to save one documented re-pin.
- **A high-ground range or damage bonus.** Not now (question 1); it needs both twins of
  TARGETING and a number to balance.
- **Destructible bridges and houses, garrisoned houses.** Not now (questions 4 and 5): they need
  neutral rows with health, AI rules and runtime terrain changes.

## Questions for Michael (answers recorded here at acceptance)
**Answered 2026-11-28 by Michael: "Ja til alle" (yes to all): every question takes option A,
the recommended one.** The ADR is accepted with these answers.

Each has options; **A is recommended** unless stated otherwise.
1. **High-ground advantage.** A: sight only (low ground does not see up without a spotter on the
   ramp, on top or in the air). B: A plus 1 tile more range when shooting down. C: A plus less
   damage from below.
2. **Ramps.** A: 3 tiles wide (2 to 4 allowed), 2 tiles long; two ramps on a plateau next to a
   start, one or two elsewhere. B: 2 wide, one ramp each (sharper chokes, more stalls).
3. **Plateau tops.** A: grass, sand, woods and houses, buildable; no ore and no start on high
   ground in this version (starts on low ground). B: ore and starts on high ground now (one more
   view row for raised oil fields).
4. **Houses.** A: they block the way, cannot be destroyed, in hamlets of 2-5. B: destructible.
   C: soldiers can hide inside (later phase).
5. **Bridges.** A: over water only, 3 wide, cannot be destroyed, together with fords. B:
   destructible bridges (later).
6. **Trees.** A: today's scrub becomes woods with trees; soldiers walk through, vehicles go
   round, no effect on sight. B: A, and units inside woods are seen only from close by. C: a
   second, dense forest that blocks everyone.
7. **Symmetry.** A: transpose, the left and the right corner, a mirror image on the screen, fair
   to the eye with cliffs. B: keep the half turn (top and bottom; one seat sees the back of its
   cliffs).
8. **Kestrel, Heron and Curlew.** A: leave the menu when the generator ships, kept only as test
   files; their ids become the landscape types. B: keep them playable as "classic maps" (they
   would need a natural redesign: three more rows). C: delete them.
9. **Landscape types and names.** A: three types with the old ids, titled "Open Plains",
   "River Valley" and "Highlands". B: keep the old titles as type names.
10. **Map sizes.** A: small 48, medium 56, large 64 (today's sizes). B: medium only at first.
11. **Old replays and map codes after a generator change.** A: refused with a short note; only
    the current version is generated. B: keep every old version (more code forever).
12. **Map seed and match seed.** A: separate, so the same map can be played again with fresh
    randomness. B: one seed for both.
13. **Skirmish options now** (the screen redo is parked). A: landscape type, size, "New map",
    the preview and the map code shown; entering a code later. B: also enter a code now.
14. **When relief turns on.** A: `walls_enabled` goes on in the main scene with the showcase map
    (P691), with relief only on maps that opt in; players see it in skirmish when the generator
    ships (P698). B: only with the generator.
15. **In-flight P656d work.** A: #733 (d1) and d4b merge as planned; d3 merges its code with the
    walls kept off in the main scene (its commit 4f9c3189 is reverted on the branch); the perf
    arena keeps its walls on. B: hold d3 until P691.
16. **Roadmap.** A: a new Phase 5 row before launch ("Natural landscape with high ground and a
    skirmish map generator"), with the acceptance criteria of the plan. B: after launch, as an
    update.

## Amendment (2026-11-29): wider and corner ramps
Written by the architect in row P680b on branch `claude/p680b-ramp-shapes` (base `main` at
bd0ebabd). No accepted line above is rewritten; where this section and §2, §9, §10, §11 or §12
differ, this section wins.

**Michael's decisions** (2026-11-29, through the lead, translated): he asked "Can the ramp be made
wider, so it fills a whole corner around?" and said yes to both of the lead's proposals: (1) wider
ramps, mixed by landscape type (Highlands mostly narrow, Open Plains mostly wide); (2) corner ramps,
a soft slope wrapping a plateau's convex corner like a natural hill, built before the landforms
(P693b). He also approved that the generator prefers ramps that climb away from the camera (screen
ne or nw, grid N or W) and uses se/sw (grid E or S) only where needed, because those read weaker at
this camera angle. Question 2's answer A ("3 wide, 2 to 4 allowed") is widened by (1).

**Holds unchanged:** two levels; `RAMP` 1 with its direction derived, never stored; cliffs as
blocked cells; no movement code and no kernel change; the sight rule (§4: every `RAMP` cell sees
up, whatever its shape); ramp clearance (§6); one page, no material, the relief band at most 640
rows.

### R1. Wide ramps
- **Rules** (`data/rules.tres`, the hard bound for every map): `ramp_width_max` 4 -> **8**
  (question R1). `ramp_width_min` 2 and `ramp_length_max` 2 stay.
- **Generator** (preset data, R8): each landscape type draws a narrow or a wide band per ramp.
- **View and art: nothing changes.** The lift depends only on the offset along the axis, the
  closed-form tap is per ramp box, the plain column tiles, and cheeks stand only at the two ends.
  The relief sprite count falls: a ramp cell draws one piece, the cliff cell it replaces up to
  three. One look check in P688c: if P688's plain piece carries a wheel track, an 8-wide ramp shows
  six parallel tracks, so P688c re-bakes the plain pieces trackless (same keys, no budget change).
- **Pathfinding and the AI:** no code reads a ramp's width. A wide ramp shortens detours and is a
  weaker choke, which is its purpose. §11 has no choke rule; the wave stages at a mouth (R7) and
  climbs as one group, abreast on a wide ramp. Clearance is unchanged and takes more build space
  beside a wide ramp; `MapCheck`'s build-space check covers it.

### R2. Corner ramp geometry
A corner ramp is one 4-connected `RAMP` component shaped as an L: its bounding box minus one
rectangle at one corner of the box (the **notch**), which is the plateau the ramp wraps. Two
straight **arms** (one climbing grid N or S, one climbing grid E or W) meet in the **corner square**
of D x D cells at the box's outer corner; D is the depth, the cells climbed. The canonical case, at
the front corner (screen bottom) of a larger plateau, heights as in the map file and as derived:

```
heights    derived: c cliff, h high, T top cell, r arm, A B O I corner square, . low
1111110    h h h h h c .
1111110    h h h h h c .
1111rr0    h h h h r r .   east arm (climbs grid W, screen nw): cols 4-5, rows 2-5
1111rr0    h h h T r r .   T = (3, 3), the top cell
11rrrr0    h h r r I B .   south arm (climbs grid N, screen ne): cols 2-5, rows 4-5
11rrrr0    c c r r A O .   corner square: cols 4-5, rows 4-5 (O outer, I inner)
0000000    . . . . . . .   the notch: cols 2-3, rows 2-3, all high
```
- **Depth** D: both arms equal, `ramp_corner_depth_min` (new rule int, 2) <= D <= `ramp_length_max`
  (2). So every corner is exactly 2 deep today. A 1-deep corner would fold (R4).
- **Arm length** (across, the corner square included): from max(`ramp_width_min`, D + 1) = 3 to
  `ramp_width_max` = 8, each arm on its own. Each arm reaches at least one cell past the corner
  square, so a bare D x D square stays a two-direction straight ramp and is refused (P681's rule
  kept). Smallest corner: 3 + 3 (8 cells); largest: 8 + 8 (28 cells, 16 low-side cells and the
  nose).
- **Orientation**, named by the way the corner square climbs (towards the notch), with the screen
  name the kit uses and its arms:

  | `dir` | climbs (grid) | notch at the box's | wraps the plateau's | screen | arms (screen) |
  | --- | --- | --- | --- | --- | --- |
  | `CORNER_NW` 4 | (-1, -1) | top-left | south-east corner (front) | n | ne + nw |
  | `CORNER_NE` 5 | (+1, -1) | top-right | south-west corner (left) | e | ne + se |
  | `CORNER_SE` 6 | (+1, +1) | bottom-right | north-west corner (back) | s | se + sw |
  | `CORNER_SW` 7 | (-1, +1) | bottom-left | north-east corner (right) | w | nw + sw |

  The transpose maps n to n, s to s and e to w, so mirrored maps need no extra rule.
- **Concave (inner) corners do not exist in this version.** A notch of low cells is refused. A
  straight ramp already fits into a concave corner, the 3 x 3 closing (P693a) rounds most of them,
  and a wrap there needs a second surface and its own pieces. Convex wraps are what "fills a whole
  corner around" asks for.

### R3. Sim rules (P681b)
- **`MapRelief.ramps`** classifies each component. `RAMP_STRIDE` 6 -> 7: `x0, y0, w, h, dir, shape,
  depth`. `shape` replaces `filled`: `SHAPE_NONE` 0, `SHAPE_STRAIGHT` 1 (the old `filled` 1, so
  P685's `== 1` test still reads straight ramps only and shows corners flat until P685b),
  `SHAPE_CORNER` 2. `dir` is 0-3 for straight ramps, 4-7 for corners, `DIR_NONE` otherwise.
  `depth` is the cells climbed (a straight ramp's length, a corner's D). A helper gives a corner's
  two arm directions (`CORNER_NW` -> N and W).
- **Validation of a corner** (`_ramp_problems`, one message each), on the authored levels:
  1. the component is the box minus exactly one corner rectangle; any other non-rectangle (T, U,
     Z, two notches) is refused as today;
  2. **cut into the plateau:** every notch cell is authored `HIGH` (this is also each arm's high
     side), and every cell just beyond the box on its two outer sides, plus the cell diagonally
     beyond the outer corner, is inside the map and `LOW`;
  3. both bands are D thick, D in the rule bounds; each arm's length in the bounds above;
  4. the **top cell** (the notch cell diagonally next to the inner corner cell, T above) is `HIGH`
     after `derive` (not `CLIFF`) and walkable on foot;
  5. every ramp cell on passable terrain (kept). An arm's far end is unconstrained, as a straight
     ramp's sides are; the generator always cuts it in (R8).
- **`derive` is unchanged**, and its invariant needs no shape: a `HIGH` cell with a `LOW`
  8-neighbour becomes `CLIFF`, so no walkable high cell ever touches a walkable low cell. Next to
  a corner the cliffs fall exactly as beside straight ramps: the rim cell beyond each arm's far
  end ((1, 5) and (5, 1) above) is a cliff and the cell behind it ((1, 4), (4, 1)) stays high. T is
  `HIGH` because its 8 neighbours are notch, arm, corner or cheek cells (true for every D >= 2).
  **Pathfinding is unchanged:** corner cells are ordinary passable cells, cliffs stay cost 0, no
  movement code or kernel is edited and the twin rule triggers no row.
- **`World.height`:** no new level, no stored direction. Nothing in the sim reads a ramp's
  direction at run time (movement, sight and placement read the level only); validation, the view
  and the AI derive it with `MapRelief.ramps`.
- **Clearance** stays |dx| + |dy| from every ramp cell, whatever the shape: T and the cells beside
  each arm are never buildable. The plateau-reach and pinch rules and ring 1 are unchanged.
- **Hashes:** `ramp_width_max` 8 and `ramp_corner_depth_min` 2 are rule scalars, so `defs_hash`
  moves (not pinned anywhere). No map changes, so the state hash and every golden stay (asserted);
  no exception number. `data/rules.tres` is under `balance.yml`'s path filter; the lead accepts or
  cancels that run.

### R4. View (P685b)
- **Per-cell ramp index**, `Relief.ramp_index(ramps, cols, rows)` (ramp number or -1 per cell),
  built once per match beside `ramp_list`. `ramp_at` reads it, because a corner's box holds its
  notch, so a box test is no longer membership. It also makes the per-rig lift lookup O(1).
- **Lift on a corner ramp** (integers, milli-tiles): with D = depth x 1000, u the offset from the
  N/S arm's low edge and v from the E/W arm's low edge (P685's `_reference` and `_offset` with each
  arm's direction on the corner's box), a = D - min(u, D), b = D - min(v, D),
  r = isqrt(a * a + b * b) (an integer square root in `Relief`, no float):
  `lift_px = LIFT_PX * (D - min(r, D)) / D`.
  In an arm's own cells a or b is 0, so it is that arm's linear rise. In the corner square the
  contours are quarter circles round the inner corner point: a rounded nose, not a mitred crease.
  It is continuous across every shared edge. Pins at D = 2000: O's centre 0 (its span 0-9 px), the
  centres of A and B 6 (span 0-16), I's centre 20 (span 9-32), the inner corner point 32.
- **No fold on a corner.** Screen x does not depend on the lift. Along a line of constant screen
  x, screen y grows by HALF_H / 1000 = 0.016 px per milli-tile of x + y, and the lift by at most
  (32 / D) x 0.707 = 0.0113 px at D = 2000. So screen y is strictly increasing and every screen
  point on a corner has exactly one ground point. This is why D >= 2 (at D = 1000 the bound is
  0.0226 and a corner would fold). The straight 1-long S/E fold of P685 stays; the generator
  never makes a 1-long ramp.
- **Taps** (`ramp_under`): an arm's own cells take P685's closed form with that arm's direction,
  reference and length D. The corner square solves the cone on the constant-screen-x line: one
  quadratic in x + y, or a bisection of at most 12 steps over its range (at most 4,000
  milli-tiles). Both are exact to 1 milli-tile; P685b picks one and the round trip pins it. The
  front-most ramp (the larger x + y) still wins.
- **Sort pad:** unchanged, `pad_px(lift)` with the corner's lift. P687's brute force adds a corner
  and an 8-wide ramp to its crafted relief. The raised mask and silhouettes are unchanged (ramps
  are not in the mask).

### R5. Art (P688c)
P688's key scheme and contract (origin x = 64, y = H - 32; light order; key band 0; the manifest;
the kit at most 5 MB). New kind `ramp_corner`, mask `<climb>_<part>`; climb n, e, w and s (question R2: all four
now); part `outer` (O), `inner` (I) and the two side cells named by the arm they continue:

| Key (`rock/ramp_corner/...`) | Canvas | Origin | Lift span |
| --- | --- | --- | --- |
| `n_outer`, `e_outer`, `w_outer`, `s_outer` | 128 x 104 | (64, 72) | 0-9 px |
| `n_side_ne`, `n_side_nw`, `e_side_ne`, `e_side_se`, `w_side_nw`, `w_side_sw`, `s_side_se`, `s_side_sw` | 128 x 104 | (64, 72) | 0-16 px |
| `n_inner`, `e_inner`, `w_inner`, `s_inner` | 128 x 136 | (64, 104) | 9-32 px |

- **16 pieces, 32 band images** (8 at 140 padded rows, 24 at 108). P688c measured the first 12
  at +108 rows tallest-first (472 to 580); **P686 packs the relief band tallest-first** (height
  descending, then key; in #747). With P689a's sorted props the band is about 736 rows, so P689b
  raises the band cap from 640 to 768 with a page-fit test (the sorted page at scale 1.0, frames
  and band under 3584 rows). P688c measures `band_rows` with the s pieces and pins it. Over 768:
  first dim by `self_modulate` (§9's lever, after the lead's one-batch check on the web preview),
  then the preset's `ramp_corner_climbs` drops s.
- **Look (Michael, 2026-11-29, on the first sheet):** the ramp must read as a ramp against both
  levels. Its earth is clearly darker than the low ground and the plateau top, and the edges seen
  at a ramp (the cheeks at an arm's far end, the lip along the top) take the slope's earth colour,
  not the cliff's grey rock, so the ramp is one bounded shape with a visible edge. This holds for
  P688's straight ramp pieces too: P688c re-bakes them (same keys and sizes).
- **No cheeks in a corner:** the corner square's sides face the foot or arm cells at the same
  lift. Each arm keeps P688's cheek pieces at its far end only; its column at the corner square is
  plain.
- The model surface is exactly R4's planes and cone, so units stand on what is drawn; the bake
  may smooth normals. Same-scene sheet: a 2-wide and an 8-wide straight ramp and the corners n, e,
  w and s with units on them, beside P688's; Michael's gate. Own models only.


**P688c notes (2026-11-29, art-director).** The corner pieces are built and the band is settled:
- **Per-key heights.** Every straight ramp piece and every corner piece is trimmed from the top to one
  empty row over its art; the width stays 128. A piece is `32 + the rows over the ground centre` high and
  its origin is (64, height - 32) per key, so the R5 table's canvases (128 x 104 and 128 x 136) are the
  untrimmed sizes and no code may read a fixed height (`WallKit.origin` takes it from the image).
  Trimmed heights: 66 (the s, w and e outer and side cells that rise least), 84 to 98 (most corner
  cells), 126 (high and whole se and sw cheeks) and 130 (north-climbing high and whole, `n_inner`).
  The look is the same: the trimmed PNGs are the untrimmed ones with the empty top rows cut (pixel diff 0).
- **Band measurement** (after the merge with P742's lit-only band and B9's skyline packer;
  `WallLayer.load_pieces`, `IsoAtlas.wall_band`, rows; the props are the 6 trees and 4 house ruins of P689a):

  | Pieces | Rows |
  | --- | --- |
  | walls, crests (no ramps, no props) | 208 |
  | + 22 straight ramps | 288 |
  | + 12 corners (n, e, w), no props | 330 |
  | + props, no corners | 362 |
  | + 22 straight, 12 corners and the props (110 images) | **402** |

- **Cap 640, unchanged.** `IsoAtlas.WALL_BAND_ROWS_MAX` stays at main's 640 (P742); the corner ramps raise
  no cap. The band is 402 rows, 238 under it. The 34 ramp pieces alone are 134 rows (22 straight 134, 12 corner 134).
- Round 2 (Michael's look check): the track is darker (value 0.34 against 0.60 for the grass of both levels),
  the cheeks and the top lip are the slope's earth colour, and the corners n, e and w are baked (12 corner keys).
- **The back corner s and the away-facing ramps (P688d, 2026-11-30).** Shipped. The four `s` pieces (`s_outer`,
  `s_side_se`, `s_side_sw`, `s_inner`, the point reflection of `n`) are in the standard kit and Heron's, so P686b's
  fallback is not used and the sandbox reaches 0 fallbacks. The plateau's back edge no longer reads flat: the crest is a cliff edge (round 2, after Michael's look): a bevelled lip on the top, a dark drop line right beyond it and a soft cast shadow on the lower ground that fades out over about 13 texels, so a ramp that climbs away from the camera and the back corner read as a drop. The bands join at cell joints with no break (a band belongs to the cell by screen column), and a crest piece is 128 x 56 with origin (64, 112) (8 rows of head over the wall canvas, for the shadow; `RIM_MAX` is unchanged for the rock). The `se` and `sw` straight pieces and the `s`
  corner take the parked drop cues, ported onto main's slope light as functions of the tone step only (a foot band,
  terrace lines every 16 steps, no stub cheeks on `se` and `sw` low and high). The relief band is 404 rows
  against the cap of 640 (the s pieces add 2; the taller crest pieces change the packed total by 0); no cap changes. One thing is left open: the crest's shadow ends at a
  ramp's side with a square cut, because a crest piece has equal ends so neighbours meet; a fade there needs end pieces (new kit keys), not done.

### R6. Drawing (P686b)
- The piece per ramp cell comes from `ramp_index` and the ramp's shape, `dir` and the cell's place:
  straight as P688 (direction, span by the row along the axis, cheek on P688's cheek columns); a
  corner's square takes its corner key by part; an arm cell takes the arm's straight key (arm
  direction, span), with a cheek only at the arm's far end.
- A missing piece (a depth other than 2 on a hand-made map) draws the arm's plain
  straight piece for the cell's band and counts one fallback. Generated maps never make one, so
  the quality suite's 0-fallback count holds.
- The cliff-face rule ("a ramp neighbour counts as raised") is unchanged. `walls_sandbox` gets an
  8-wide ramp and the corners n, e, w and s.

- **The end columns' walls from the neighbour heights (B21, 2026-12-01).** Shipped. R6's cheek by span alone
  assumed every ramp's low span juts out of the plateau, so a ramp cut into the plateau for its whole depth
  (the showcase's, and the far ends of corner arms) left the plateau's cliff face over the low span undrawn: an
  open triangle of plateau grass. `RampKit` now reads the height layer (`wanted`, `piece` and `is_fallback` take
  `height` and `cols`; empty heights give the old keys). For each end column of a straight ramp or corner arm:
  back wall B when the cell beside the min end column is HIGH or CLIFF, front face F when the cell beside the max
  end column is not. Low span: B and F `back_front`, B `back`, F `cheek`, none `plain`; high span: B `cheek`, else
  `plain`; whole as before. Ramps that jut out give today's keys. Six new pieces,
  `rock/ramp/<dir>_low_back` and `ne`/`nw_low_back_front` (128 x 126), join `high_<dir>_cheek`. P688d's rule stands:
  the `se` and `sw` pieces have no front stub, so they have no `back_front` and `RampKit` gives `back`.

### R7. AI (§11, P683)
- `PlayerView`'s ramp facts come from `MapRelief.ramps`, shape included, as **mouths** (a foot
  cell and a top cell). A straight ramp has one, at the middle of its long sides (the lower index
  on even widths; the top is the walkable high cell nearest the middle). A corner has three: each
  arm's middle (own cells) and the nose (foot = the low cell diagonally beyond O, top = T).
- Staging, `AiUnseen`'s climb and "the nearest ramp" take the mouth with the smallest ground
  distance (ties: the lower foot cell). The scout visits each ramp's top once (a corner's T).
- No AI rule reads a width and no new number is added. P683's crafted relief adds an 8-wide ramp
  and a corner n.

### R8. Generator (P693b, preset data)
`MapGenPresetDef` gains, checked by `problems()` and by a test against `data/rules.tres`'s bounds:
`ramp_depth` (2), `ramp_narrow_min`, `ramp_narrow_max`, `ramp_wide_min`, `ramp_wide_max`,
`ramp_wide_percent`, `ramp_corner_percent`, `ramp_corner_arm_min`, `ramp_corner_arm_max`,
`ramp_corner_climbs` (bits n 1, e 2, w 4, s 8; 15 = all four, question R2).

| Type | Narrow | Wide | Wide share | Corner share | Corner arms |
| --- | --- | --- | --- | --- | --- |
| `map_3` Highlands | 2-3 | 5-6 | 20 % | 15 % | 3-5 |
| `map_2` River Valley | 2-4 | 5-7 | 45 % | 25 % | 3-6 |
| `kestrel_flats` Open Plains | 3-4 | 5-8 | 70 % | 40 % | 4-8 |

- **Site order** per plateau (deterministic): class 0 first (a straight ramp climbing ne or nw, on
  the plateau's south or east edge, or a corner n), then class 1 (straight se or sw, corners e and
  w); then the route score, then the lower cell index. A class-1 site is taken only when no class-0
  site meets the plateau's need (its ramp count, the route side, reachability, build space). A
  corner s (both arms climbing se and sw) is class 2: taken only when no class-0 or class-1 site
  meets the need, which keeps Michael's ne/nw preference.
- **Per site**, in this draw order from the mapgen stream: corner or straight
  (`ramp_corner_percent`, only on a convex corner whose two edges each hold an arm), then narrow or
  wide (`ramp_wide_percent`), then the width in that band (uniform). Straight ramps are
  `ramp_depth` long. Each arm and each straight ramp leaves at least one high cell before the
  plateau's next corner and before another ramp (two touching ramps would be one component and be
  refused).
- The quality suite reports the shares per type (width band, shape, class) and asserts class 0
  above class 1 on every type. The numbers above are first tuning; the lead tunes them after
  Michael's P698 gate. Any change moves `MapGen.VERSION` (its digest covers the presets).

### Rows
P681b (sim rules), P685b (view lift and taps), P688c (corner art) and P686b (ramps in the sorted
world, the split of P686 taken now) are in the plan's table and its amendment section, with the
edits to P683, P686, P687, P691, P693b and P696.

### Alternatives considered
- **A mitred corner** (lift from min(u, v)): exact with no square root, and the side cells A and B
  are then plain arm pieces (2 corner pieces per orientation, not 4). Rejected: the straight
  crease and square contours read as man-made, against Michael's rule 1.
- **A stored ramp direction, or a new height level for corners:** rejected; the shape gives it.
- **1-deep corners:** rejected; they fold (R4).
- **Concave corners:** not now (R2).

### Questions for Michael (answers recorded here)
Each had options; A was recommended. Answers from Michael, 2026-11-29, through the lead.
- **R1. Largest ramp width.** A: 8 in the rules; Highlands' wide ramps go up to 6, Open Plains' up
  to 8 (an 8 + 8 corner wraps most of a plateau's front). B: 6 everywhere (fewer open plateaus,
  more chokes). **Answer: A, 8.**
- **R2. The back corner** (the plateau's top corner on screen, where both arms climb towards the
  camera and read weakest). A: not in this version: the kit has 12 corner pieces, not 16, which
  keeps the page under 640 with margin, and the generator never makes one; it can come later with 4
  pieces and one data bit. B: all four orientations now (the page then probably needs the dim
  lever). **Answer: B, all four now.** The kit has 16 corner pieces (R5), the presets'
  `ramp_corner_climbs` is 15 with the s corner as class 2 (R8), and P686b draws it (R6). The page
  holds it under the 768-row band cap that P689b sets for the props.

## Amendment (2026-11-29, P694c): natural outlines
Michael approved P656g's edge pieces (rock edges with rounded corners and uneven sides, shores
coloured by the neighbouring terrain) on the condition that the map layout uses them properly.
The generator's 3 x 3 opening and closing, square raised corners, the diagonal river band and the
leftover pocket rock still make straight and square outlines. The plan's amendment "natural
outlines" has the measurements, the pass, the tests and the rows (P694c, P694d). Rule changes:

- **§12's shape rules gain O1-O6**, measured on the cell grid for water, rock and raised ground:
  straight runs of at most 5 edges, staircases of at most 6 cells, square turns at most 100 per
  mille, at most 1 square turn on a blob of 12 cells or more, at least 300 turns per 1000 outline
  edges, and every water, rock and raised cell in one of **37 exact neighbourhood patterns**.
  Edges at ramp frames and crossings are exempt. The numbers live in `data/mapgen/outline.tres`
  (`MapOutlineDef`), which the presets reference; no number is a literal in code.
- **§12's "the shape rules keep every neighbourhood inside the set that has an exact piece" is made
  exact:** the 37 patterns are base, 4 inner, 16 side and 16 outer neighbourhoods (the kit's 13
  keys); the other 219 count as kit fallbacks in P696 even where `TerrainKit` substitutes a key.
- **The outline pass** (`MapOutline`, after the ramps, frames kept) uses no new `DetRandom` draw
  (it reads the symmetric noise field), visits the canonical half only, never disconnects low
  ground and never splits a plateau top. O1, O2 and O6 hold by construction, O3-O5 by the preset
  numbers, proven by the quality suite; what the pass cannot fix is counted as a miss and never
  refuses a map. `MapGen.VERSION` 5.
- **Raised corners** (P693b's note: "a `corner_raise` square") become a noise-wobbled quarter disc
  (`corner_wobble`, preset data).
- **Pockets** (P694's note: "a passable low cell no start reaches becomes rock"): a filled cell
  outside the 37 patterns becomes water when it touches water; a pocket enclosed by cliffs alone
  stays rock.
- **Budget:** the pass costs at most 2 x (size^2 + 3 x `cells_max`) visits an attempt (15,392 at
  64 x 64); `visit_budget` stays 3 M. When the budget runs out, the generator builds the fallback
  recipe, as P694's note already says; the code is fixed to match (a B row before P694c), because
  today it returns no map (Highlands 64, seed 6).
- **Hand maps:** the tutorial maps are reshaped to the rules (P694d, exception 30). Kestrel Flats,
  Heron Fords and Curlew Crags stay as they are and leave the catalog in P698 (§13): Michael
  answered O-Q1 A on 2026-11-29. The perf maps, `walls_sandbox` and `controls_test` stay fixtures.
- No Command, no sim state, no kernel and no World golden change in P694c.

### Implementation notes (P694c, 2026-11-29)
`MapGen.VERSION` is 6 (B8 took 5). `MapOutline` is `game/sim/mapgen/MapOutline.gd`; its numbers are
`data/mapgen/outline.tres` (`MapOutlineDef`), referenced by the three presets. No `DetRandom` draw,
no World golden.

- **"0 misses" is not met.** On the 114-map quality grid (P694's 54 maps and 20 seeds per type at
  64) 22 maps have a water defect, 61 a raised-ground defect and 95 a rock defect left as a counted
  miss (`Result.outline_misses`). The water and raised defects are mostly a river beside a plateau
  (neither a notch nor a bump fits between them) and ridge strips two cells wide. Closing them needs
  a landform rule (the bank line or the placement), not more search in the pass. A defect is never
  silent: the suite checks that a broken O1, O2 or O6 rule on water or raised ground comes with a
  miss.
- **Ratchets, exact.** The suite pins the measured counts per class and fails if one goes up:
  maps with a defect (water 22, raised 61, rock 95), rock cells outside the 37 patterns (1,150, both
  halves), O4 blobs (water 55, raised 161, rock 65), O5 blobs (water 4, raised 34, rock 3). O3 holds
  under 100 per mille in every class (water 33, raised 44, rock 64).
- **Four raised-ground guards beyond the plan** (a fill creates no plateau top; no HIGH/LOW corner
  pinch; a cut keeps the tops of its plateau joined, checked on the ring two cells off; a cut
  touches low ground). Without them MapRelief rejected a third of the attempts (no ramp for a new
  top, corner touches): 480 attempts on the grid against 302 with the pass off; with them 282.
- **Staircase break.** The plan's 2 x 2 notch or bump leaves cells outside the 37 patterns. A bump
  adds the two cells the middle cell's open edges face (the diagonal between them stays a dent); a
  notch removes the middle cell and the next one. A staircase is split at its middle and each part
  again (shifts 0, +-1, +-2). **Corner rounding** falls back to depth 1 where `round` does not fit
  (a blob three cells wide).
- **Cost bound as built.** Per class: the grid once, `passes` sweeps, the repair queue and a final
  audit sweep, each of at most `cells_max` list cells: 2 x (size^2 + (`passes` + 2) x `cells_max`)
  = 17,792 at 64 x 64. The charge counts one visit per queued cell; each reads up to about 100 cells
  (windows, rings), a constant factor not charged. The pocket repair charges the grid once and the
  canonical rock cells per sweep (at most 8). Highlands 64 seed 6 needs 7 attempts and 2,465,346
  visits, so it no longer runs out of the 3 M budget; the budget-out test cuts the budget to 1 M.
- **Pocket rule as built.** After the pocket fill, a rock cell outside the 37 patterns becomes water
  when a 4-neighbour is water and the water round it stays in the patterns, on no run over
  `run_max` and on no staircase over `stair_max`; sweeps repeat until none changes (at most 8). One
  that cannot stays rock and is counted as a miss. A preset without an outline skips the pass and
  the repair. Most of the 1,150 rock cells outside the 37 patterns (95 of 114 grid maps) are pockets
  enclosed by woods, houses or cliffs with no water neighbour. Turning such a cell back into its
  original ground would give 0, but it is rejected (lead, 2026-11-29): it leaves walkable ground no
  start reaches, where a building could stand that ground units cannot reach and the AI or pathing
  could pick. P696 counts these cells as fallbacks.
- **Follow-up row (lead, 2026-11-29): rock pockets to exact shapes.** Grow each pocket to a blob
  inside the 37 patterns, under the same connectivity guard, as a design job of its own. P698 does
  not turn generated skirmishes on until that row lands, or until Michael accepts the fallbacks at
  his phone check.

### Rock pockets (follow-up b, 2026-11-29)
Rock growth: each rock cell the water rule leaves outside the 37 patterns grows into a blob inside
them. `MapGen.VERSION` 7. Built as designed, with the numbers below.

- **Where rock may grow.** Only over low, dry, plain grass or woods. Never over houses, ore, a
  bridge or ford, a ramp cell, a ramp frame cell or a cell beside one, or any cell within
  `grow_clear` (2) of a start or an ore cell (keeps the build square and ore's ring 1 clear). Woods
  may be covered (the lead, 2026-11-29: scatter, a rock outcrop in a copse reads fine) up to
  `grow_woods_permille_max` (100) of a map's woods: without the cap one grid map lost 4 of its 6
  woods, with it no map loses more than 10 per cent. Rock never grows onto raised ground.
- **Shape and order.** A 4 x 4 square without its corners (12 cells, no square turn), else a 2 x 2
  block (its corners are square turns). For each bad rock cell, in ascending index over the
  canonical half, each anchor of the round shape and then of the square is tried in order; the
  first blob that is legal and leaves fewer rock cells outside the patterns in its windows is taken,
  every cell written with its partner. No `DetRandom` draw. Water still wins where it can (the
  P694c water rule runs first).
- **The guard.** Covering a cell keeps its walkable 4-neighbours one piece in its ring, on both the
  foot and the tracked walk grids of `MapCheck`, which are kept up to date; nothing is ever made
  walkable. `MapCheck` measures the ore distances again after the growth.
- **Stop rule.** Sweeps stop when one changes nothing, after `grow_sweeps` (4), or at
  `grow_cells_max` (400) cells added per map. A cell still outside the 37 stays rock and is a miss.
- **Cost bound, charged before the work.** The grid once, then per sweep 16 anchor tries per listed
  cell (the list grows by the cells added), at most `grow_sweeps` x 16 x (canonical rock cells +
  added); each try reads a few dozen cells (a constant factor, as for the pass).
- **Measured on the 114-map grid** (P694c to this row): rock cells outside the 37 1,150 to 871, maps
  with a rock defect 95 to 88, rock O4 65 to 72, rock O3 64 to 109 per mille (the 2 x 2 blocks'
  corners are square turns, so rock O3 is pinned apart from the plan's 100), O5 3 to 3; water and
  raised unchanged; 282 attempts, no fallback; 345 cells grown, 277 of them woods. Without the
  woods cap: 534 cells outside, 71 maps, 960 grown, 752 woods. What is left is mostly rock beside a
  ramp frame or in a pocket whose room is woods past the cap; a landform or placement rule would
  close it, not a larger cap.
- **Rock O3 over the plan's 100 (the lead, 2026-11-29, option A).** Rock O3 is pinned at 109 per
  mille as its own constant because of the 2 x 2 blocks' square corners; round blobs only would
  keep it near 65 but fix only 111 cells (1,039 left on 94 maps). A possible later polish: round
  the grown 2 x 2 blocks with P694c's corner pass (option C). The 10 % woods cap stays.
- Look approved by Michael 2026-11-29 (relayed by the lead; the 3-map proof sheet on claude/rock-pockets-proof).

## Status note (2026-12-15, P699)
Implemented through P698d (#1185) and P698c (#1189): every skirmish map is generated (three
landscape types, SMALL / MEDIUM / LARGE = 48 / 56 / 64, MEDIUM at first), the map code and NEW MAP
are on the Skirmish screen, and the catalog lists the three types instead of the three fixed maps.
The GDD's "Maps (MVP)" is rewritten (P699). The three fixed skirmish maps stay in the project as
the templates of the types, the menu fallback and CI's fixed-map controls (§13; the inventory and
the gates to retirement are in the plan's "P699 close-out"); retiring them is a later row.
Open against the ROADMAP numbers: "0 kit fallbacks" over 200 seeds (the latest quality sweep,
`MapGen.VERSION` 13, has 0 problems and 0 asymmetric maps but 155-831 ground-edge fallbacks per
type and size, 3,759 in all; the number waits on Michael), the generated balance sweep's seat split
on `main`, and the phone's generation time and relief budgets.

Note (2026-12-15, Michael): the fallback number is decided: the fallbacks are counted and
reported, not a gate (the note under §12). The 3,759 of the latest sweep stand as reported. Still
open: the generated balance sweep on `main` (run 49496470292: 63 of 180 matches timed out) and the
phone's numbers.

## Amendment (2026-12-16, row 241a): sight up at the edge
Amends section 4 (the rule). Michael, 2026-12-16, after a phone look at a generated Skirmish where
a scout stood at the edge of a plateau and the fog beyond it never cleared: "the biggest fault is
that you can't see the high ground: fix it. And the fog that hides the high ground must clear when
you drive up to the edge, so you can see the high ground."

- **The rule.** A ground viewer on `LOW` ground also stamps the `HIGH` and `CLIFF` cells of its
  disc that lie within `sight_up_tiles` of it, centre to centre, by the disc's own metric
  (`dx^2 + dy^2 <= sight_up_tiles^2`). Its sight radius still caps it, so the reach is the smaller of the
  two. At an edge it clears the one-cell cliff band and the first plateau cells behind it; a few tiles
  from the edge it shows nothing up there, as before. Ramp, `HIGH`, `CLIFF` and air viewers see
  as section 4 says; cliffs still block movement; one spotter still lights the plateau for
  every unit of the player (`Targeting.sees` reads `fog.visible`).
- **One number, `K = sight_up_tiles`, default 3** (`data/rules.tres`, `RulesDef.sight_up_tiles`,
  copied to `World` and `FogGrid.sight_up_tiles`). The lead's framing was N tiles to the edge plus M past
  it. One K covers both with one number and one integer compare per raised cell of a disc: a unit
  at distance d from the band sees K - d plateau tiles deeper, so the nearer it drives the more it
  shows, which reads as "the fog clears as I drive up". With K = 3, at the edge: the band and about
  two plateau cells. The script default of `RulesDef` is 0 (the original rule), as for
  `blackout_sight_cut`, so a hand-built World and the frozen arena rules keep section 4 as written; the
  shipped file says 3. A negative number counts as 0.
- **Where.** `FogGrid.stamp` (GDScript reference) and `fog::stamp` in `core/fog.cpp` (the FOG kernel,
  which reads `FogGrid.sight_up_tiles` through `world_access.h`), in one change with the lockstep
  tests. The stamp and unstamp of one row read the same static facts, so the counts stay symmetric;
  the walk is the same, so `stats[FOG_CELLS]` does not move.
- **Effect on the AI.** Easy and Normal AI read only their own player's sight, so they see the
  edge cells too. The balance sets of generated maps move; they are re-run in CI, not here.
- **Not changed:** combat (no high-ground bonus), movement, the satellite and strike reveals.

## Amendment (2026-12-21, WOOD2): separate caps for relief and props
Amends section 7, **Budgets**, "Sorted items". Measured after WOOD1 (#1290, ADR 0071) and row
254's crest shades (#1286), on the 30 generated maps of the rock-to-woods plan (kestrel_flats, map_2
and map_3; size 56 seeds 1-6, size 64 seeds 1-4), fog off. A count is `WallLayer.piece_count()`:
every sorted canvas item of the relief (tops, faces, rims, crest shades, ramps) plus the props
(trees and houses, `WallLayer.prop_count()`).

- **The old pin did not hold.** Before WOOD1 the worst 64 map already drew 3,280 items, 3,278 of
  them relief, against the 2,400 of section 7. No test enforced it.
- **WOOD1 lowered relief and raised props.** Rock pockets drew wall tops and faces; as woods they
  draw trees. The worst 64 map now draws 3,860 items (map_3 64 seed 4: 2,789 relief, 1,071 props).
  The worst relief is 2,837 (kestrel_flats 64 seed 3). The worst props are 1,379 (kestrel_flats 56
  seed 6). That 56 map draws more props than any 64 map, so the props cap is set from it.
- **The caps.** The one total of 2,400 becomes two caps per map, each the sweep's worst plus about
  15 %:
  - **relief items: at most 3,300;**
  - **props: at most 1,600.**
- **The pin.** `tests/view/test_relief_sprite_caps.gd` pins the worst 64 map by total, map_3 64
  seed 4, exactly (3,860 items, 1,071 props) and checks both caps. A change to what the relief or
  the woods draw re-pins it with its reason. The 30-map sweep is not in `mapgen-quality.yml`: that
  runner is a headless `SceneTree` script without the match scene or `WallLayer`, and adding them
  is more than a report line.
- **The lever stays.** If the phone card (P692) on a 64 relief map shows CPU cost from sorted
  items, draw each row's tops in its row node's own `_draw()`: one canvas item per row instead of
  one per top, which removes most of the relief items.

Counts per map ("before": #1286 on the pre-WOOD1 generator, rock in the pockets; "now": #1286
merged with main 4a06809, woods in the pockets):

| Map | Size | Seed | Relief before | Props before | Relief now | Props now |
|---|---|---|---|---|---|---|
| kestrel_flats | 56 | 1 | 944 | 289 | 944 | 289 |
| kestrel_flats | 56 | 2 | 1,641 | 24 | 1,641 | 24 |
| kestrel_flats | 56 | 3 | 2,149 | 36 | 1,693 | 784 |
| kestrel_flats | 56 | 4 | 989 | 166 | 989 | 166 |
| kestrel_flats | 56 | 5 | 1,540 | 131 | 1,528 | 140 |
| kestrel_flats | 56 | 6 | 2,124 | 193 | 1,482 | 1,379 |
| kestrel_flats | 64 | 1 | 1,769 | 64 | 1,769 | 64 |
| kestrel_flats | 64 | 2 | 3,085 | 114 | 2,620 | 904 |
| kestrel_flats | 64 | 3 | 3,126 | 108 | 2,837 | 638 |
| kestrel_flats | 64 | 4 | 2,514 | 118 | 2,514 | 118 |
| map_2 | 56 | 1 | 1,331 | 119 | 1,245 | 257 |
| map_2 | 56 | 2 | 1,963 | 30 | 1,931 | 83 |
| map_2 | 56 | 3 | 2,017 | 234 | 2,017 | 234 |
| map_2 | 56 | 4 | 2,227 | 103 | 1,588 | 1,173 |
| map_2 | 56 | 5 | 2,206 | 352 | 2,044 | 678 |
| map_2 | 56 | 6 | 1,310 | 108 | 1,310 | 108 |
| map_2 | 64 | 1 | 2,085 | 14 | 2,068 | 43 |
| map_2 | 64 | 2 | 2,692 | 185 | 2,418 | 783 |
| map_2 | 64 | 3 | 2,214 | 126 | 2,118 | 250 |
| map_2 | 64 | 4 | 2,317 | 164 | 2,108 | 526 |
| map_3 | 56 | 1 | 2,766 | 77 | 2,571 | 459 |
| map_3 | 56 | 2 | 2,372 | 134 | 2,160 | 558 |
| map_3 | 56 | 3 | 2,864 | 5 | 2,440 | 784 |
| map_3 | 56 | 4 | 2,231 | 94 | 2,066 | 332 |
| map_3 | 56 | 5 | 1,751 | 114 | 1,745 | 119 |
| map_3 | 56 | 6 | 2,003 | 114 | 2,003 | 114 |
| map_3 | 64 | 1 | 2,418 | 126 | 2,418 | 126 |
| map_3 | 64 | 2 | 2,730 | 93 | 2,303 | 995 |
| map_3 | 64 | 3 | 3,160 | 31 | 2,739 | 768 |
| map_3 | 64 | 4 | 3,278 | 2 | 2,789 | 1,071 |
