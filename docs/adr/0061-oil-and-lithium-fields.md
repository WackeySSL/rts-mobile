# ADR 0061: Mixed fields: Ironward pumps oil and gas, Facet extracts lithium brine

**Amended 2026-12-01. In short, for Michael:** oil and salt no longer share a field. Every field
is now all one kind. In a match of Ironward against Facet, each field belongs to the side whose
base is nearer: it holds oil or gas if that side is Ironward, or salt pans with lithium brine if
it is Facet. Each field has one prop: a pumpjack or a wellhead, or a brine intake. An oil or gas
field and a salt field never touch: at least 6 empty tiles lie between them on every map. The maps
are symmetric, so every field near one base has a twin near the other base, and the twin belongs
to the other side. Both sides get the same fields at the same distances, and no map needs an edit.
From each field near your base you get exactly what you got from it before. Only your share of the
fields near the enemy's base is gone. Matches of Ironward against Ironward, or Facet against
Facet, stay exactly as they are. Fights over fields become raids: you hurt the enemy's income by
attacking its tankers and refineries, not by mining its field. Michael answered both questions
on 2026-12-01: the nearer side owns each field, and the gap is 6 tiles.

*The two paragraphs below are the summary as accepted on 2026-11-29 and the 2026-11-30 amendment.
The 2026-12-01 amendment above supersedes both; they stay as the record.*

**In short, for Michael:** every resource field now holds two kinds of cells side by side, dark
oil pools and white salt pans, in a chequer. Ironward's tankers take only the oil cells and Facet's
only the salt (lithium brine) cells. So both sides still fight over the same fields, and each side
gets exactly half of every field. Each cell holds twice as much as today, so a side's income from a
field is what it is today. In a mirror match (Ironward against Ironward, or Facet against Facet) the
whole field is the shared kind and the numbers are exactly today's. Facet's refinery becomes a
lithium plant, the **Salt Hall**, and its tanker a brine collector, the **Brine Runner**. The
three maps keep their fields: the chequer splits every field of theirs exactly in half.

**Amended 2026-11-30 (Michael: clumps instead of the chequer, then "the chessboard is fine, just
bigger"):** the chequer's squares are now 2 x 2 cells instead of one cell. A field reads as a few
oil squares and a few salt squares, still exactly half each, and still the same on both seats'
fields. The three maps and both tutorials keep their fields unchanged (§2, as amended). Michael
said yes to the 2 x 2 proof picture on 2026-11-30.

Status: **accepted, 2026-11-29; §2 amended 2026-11-30** (the block chequer; notes in §3, §5, §6,
§10, Consequences and Alternatives); **§2 amended again 2026-12-01** (below). Michael's answers
are below (relayed by the lead). He chose the direction the same day ("Same fields, lithium",
refined: "each resource area mixes oil cells and lithium-brine cells, so both factions still fight
over the same areas"). Written by the architect on branch `claude/exit-unload-plan` (base `main`
at 23ad621b). Plan: `docs/plans/2026-11-29-production-exit-and-unload.md`, part 3 (rows
P810-P822).

Amendment of 2026-12-01: one kind per field, and fields of different kinds apart (§2; notes in §3,
§4, §5, §6, §7, §10, Consequences, Alternatives and Questions). The principle is Michael's
decision. The rule for the middle fields, the gap of 6 tiles and the yield of 100 % are proposed by
the architect (row P824, branch `claude/separate-fields-plan`, base `main` at c7c31bcd3). They
stand once the lead and Michael answer the 2026-12-01 questions at the end. Plan:
`docs/plans/2026-12-01-separate-fields.md`.

Number check: 0058 (`claude/s17-intro-video-plan`) and 0059 (`claude/fx-plan`) are taken on open
branches, 0060 is this plan's part 1-2 ADR, and no branch has an 0061.

## Michael's answers (2026-11-29)
1. **Names: Salt Hall** (Facet's refinery, today "Fuel Works") and **Brine Runner** (its harvester,
   today "Fuel Runner"). Name screen: done 2026-11-29 by web search, as ADR 0032 did; no hit.
   P820 writes them in.
2. **Mirror matches:** every cell becomes the shared kind at match start, at today's numbers (§2).
3. **Pattern:** the single-cell chequer (§2). *Amended 2026-11-30: Michael saw the chequer in
   P811's proof (oil and brine alternating cell by cell) and chose "larger clumps instead", then
   narrowed it: "the chessboard is fine, just bigger". The pattern is a block chequer of 2 x 2
   squares (§2, as amended).*
4. **Hint:** none at first. P821 stays conditional on the look gate of P817.
5. **Contested fields:** that a field can no longer be emptied to starve the enemy is OK (§3).
6. **Lithium look:** as proposed in §7. Michael sees screenshots before each art row merges.

*Notes 2026-12-01 to the answers above:* answer 3 (the pattern) is superseded by Michael's decision
below; answer 4's hint (P821) is withdrawn, because a field holds one kind and there is nothing
inside it to tell apart; answer 5 holds more strongly: a side never mines the other side's fields
at all. Answers 1, 2 and 6 stand.

## Michael's decision (2026-12-01)
"olie/gas og salt/lithium. jeg har besluttet at de ikke må stå sammen, det er for underligt og
unaturligt." In English: oil/gas and salt/lithium must not stand together; it is too strange and
unnatural. Relayed by the lead. It supersedes answer 3 and §2's chequer: a field is all one kind,
and fields of different kinds never touch (§2, as amended 2026-12-01).

It amends, by dated notes in P810 (the accepted texts stay):
- ADR 0017 §5 and ADR 0018 §2-§3 (one ore terrain, any harvester takes any cell): a cell has a
  kind and a harvester a kind (§1, §4).
- ADR 0023 (factions): Facet's economy is lithium brine, not fuel (§9).
- ADR 0055 §12 (the map generator's ore fields and its VERSION): fields of an even size
  with exact halves, VERSION 8 (§6; P694c, #799, took 6 and the rock pockets, #807, take 7).
- GDD "Economy", "Buildings" and "Maps" (§9).
- *Added 2026-12-01 (P824, dated notes; the accepted texts stay):* ADR 0017 §5 and ADR 0018 §3
  (a field, not a cell, has a kind; the yield is the rules' own), ADR 0055 §12 (the generator's
  seat and gap checks, `MapGen.VERSION` 10), the missions plan's note on mission fields, and the
  exit plan's rows P821 (withdrawn) and P822 (re-scoped).

## Context

### Where fields, amounts, regrowth and target choice live today (read on `main`)
- **Field cells are a terrain.** The terrain `ore` (symbol `o`, cost 10 for every class,
  `data/terrain/standard.tres`, `Resource_ore`). `WorldLoad._load_map` lists the cells of the first
  terrain with id `World.ORE_ID` (`game/sim/World.gd:114-115`) in ascending order in `ore_cell`
  (`game/sim/WorldLoad.gd:145-180`; `World.gd:408-410`, "an ore cell for the whole match").
  `ore_cell` is in `MAP_ARRAYS`, so in the map digest (`game/sim/WorldShape.gd:202-205`,
  `game/sim/WorldHash.gd:90-97`).
- **Amounts.**
  - `ore_amount`, one per `ore_cell` entry (`World.gd:520-521`), filled with `ore_start` at load
    (`WorldLoad.gd:558-559`) and hashed in the `ore` section (`WorldShape.gd:176-177`).
  - The rules: `ore_start = 20`, `ore_cell_max = 20`, `ore_regrow_ticks = 150`,
    `credits_per_ore = 25` (`data/rules.tres:23-26`). They are copied in `WorldLoad.gd:386-388`,
    are `RULE_SCALARS`, and are covered by `defs_hash` (`WorldShape.gd:251-253`,
    `WorldHash.gd:65-75`).
- **Regrowth:** `Harvest._regrow`, +1 per cell below `ore_cell_max` on ticks with
  `tick % ore_regrow_ticks == 0` (`game/sim/Harvest.gd:187-195`).
- **Full, half, dry** is view only: `FieldLayer.stage_of`, by thirds of `ore_cell_max`
  (`game/view/FieldLayer.gd:43-48`). The cap comes from the scenario's `RulesDef`, not the snapshot
  (`game/view/GroundLayer.gd:11`, `:266`).
- **Target choice.**
  - `Harvest._scan` picks the nearest cell with ore, ties toward the map centre, then the cross
    side (`Harvest.gd:244-275`). Its callers: SEEK's `_pick` (`Harvest.gd:223-235`), the
    auto-resume `_resume` (`Harvest.gd:290-295`) and the HARVEST Command, which gives one cell to
    every harvester of the Command (`apply_harvest`, `Harvest.gd:162-171`).
  - MINE takes from the row's `harvest_slot` (`Harvest.gd:105-114`).
  - The input mirrors the sim's test: `OrderRules.ore_within` and `near_field`
    (`game/input/OrderRules.gd:80-113`).
- **The C++ kernels touch none of it.** The kernels are FLOW, TARGETING, SEPARATION, INTEGRATE and
  FOG (`native/sim_kernels/src/bind/kernel_*.cpp`). A search of `native/sim_kernels` finds no
  ore, cargo or harvest code. ECONOMY (`Harvest.run`) is called directly from `Sim.step`
  (`game/sim/Sim.gd:96`), with no native gate. **No kernel twin is needed.**
- **Oil and gas.** Fields already have a look-only kind: `MapDef.field_kinds` (oil or gas per
  field, for example `data/maps/kestrel_flats.tres:75`), drawn by `FieldLayer` (`FieldLayer.gd:14-17`)
  and written by the generator (`game/sim/mapgen/MapFeatures.gd:113`, `:129-130`;
  `MapCheck.gd:242`). The sim ignores it.
- **Factions per player** are `ScenarioDef.factions` (`game/sim/defs/ScenarioDef.gd:20-23`), and the
  scenario path is in the replay header (`game/sim/Replay.gd:28-44`). Mirror scenarios exist:
  `data/scenarios/skirmish_*_fossil_mirror.tres` and `*_renew_mirror.tres`. A generated skirmish
  keeps the scenario as "the template of the side pairing" (`game/core/MatchSetup.gd:60-63`).
- **The AI's site choice:** `AiEconomy._orient` picks, once, the explored ore cell nearest the
  Headquarters. On relief it uses walking distance (`game/ai/AiEconomy.gd:392-442`); the refinery
  is placed toward it (`AiEconomy.gd:297-320`). The AI has no other expansion scoring, and it
  never sends HARVEST: harvesters run the sim's loop. `PlayerView.ore_cells` is the static list
  (`game/sim/PlayerView.gd:140-142`, `:309`).

### The shipped fields split exactly in half by a chequer
Every field (8-connected `o` cells) on every map a player sees has an even size. The chequer
`(col + row) % 2` splits each one exactly in half, measured on `main`:

| Map | Size | Fields (cells) | Even / odd cells per field |
| --- | --- | --- | --- |
| `kestrel_flats` | 64 x 64 | 12, 12, 16, 16, 12, 12 | 6/6, 6/6, 8/8, 8/8, 6/6, 6/6 |
| `curlew_crags` | 56 x 56 | 12, 12, 12, 8, 8, 12, 12, 12 | all exact halves |
| `heron_fords` | 60 x 60 | 16, 12, 12, 12, 12, 16 | all exact halves |
| `tutorial_basics`, `tutorial_drills` | 36 x 36, 32 x 32 | 12, 12 | 6/6 |
| `perf_bases` (a perf fixture) | 54 x 24 | 9, 9, 9, 9 | 5/4 or 4/5: **not exact** |

- The generator's default field is 3 x 3 (`game/sim/defs/MapGenPresetDef.gd:73-74`), 9 cells:
  not exact either.
- **Seat symmetry.** A half turn maps `(c, r)` to `(W-1-c, H-1-r)`, and `c + r` keeps its parity
  when `W + H` is even. A transpose keeps `c + r`. Every shipped map is even, so a cell and its
  mirror have the same kind, and both seats' fields have the same layout.
- *Note 2026-11-30 (§2 amended to a block chequer of 2 x 2 squares):* every field in the table is a
  rectangle with a side of 4 (4 x 3, 3 x 4, 4 x 4, 4 x 2), so the block chequer splits each one
  exactly too, at any position; `perf_bases`' 3 x 3 fields still do not split and become 4 x 3 in
  P812. The symmetry condition for squares of 2 is in §2.
- *Note 2026-12-01 (§2 amended to one kind per field):* the exact halves no longer matter. A field
  goes whole to the seat whose Headquarters is nearer; §2 has the per-seat table, and no field of
  any map maps onto itself.

## Decision

### 1. Two harvest kinds
- `World.HarvestKind { FOSSIL = 0, LITHIUM = 1 }`: oil and gas for Ironward, lithium brine for
  Facet.
- `UnitDef.harvest_kind: int` (data): `harvester.tres` 0, `renew_tanker.tres` 1. It is copied into
  `type_harvest_kind` (`TYPE_ARRAYS`, so in `defs_hash`).
- Ids stay (§8).

### 2. A field's kind is derived at load, not stored in the map
**Amended 2026-12-01 (Michael: "olie/gas og salt/lithium. jeg har besluttet at de ikke må stå
sammen, det er for underligt og unaturligt", that is, oil/gas and salt/lithium must not stand
together; it is too strange and unnatural).** A field is all one kind, and fields of different
kinds never touch. The block chequer (§2 as amended 2026-11-30) and the single-cell chequer (§2 as
accepted 2026-11-29) are superseded; both follow below as the record. What stays: the kinds are
derived once at load, the mirror and factionless rules, "not hashed", and determinism. Plan:
`docs/plans/2026-12-01-separate-fields.md` (rows P824-P829, P822 re-scoped).

- **Fields.** A field is an 8-connected group of ore cells, as `MapCheck.fields` and `FieldLayer`
  group them. `WorldLoad` labels them once at load, in ascending `ore_cell` order.
- **Seat anchors.** For each player `p` whose listed faction's roster has a harvester, the anchor
  is the position (milli) of `p`'s first spawned building row: the lowest row index whose type has
  a footprint. A building's position is its footprint centre (`game/sim/Buildings.gd:7`). If `p`
  has no building, the anchor is its first spawned row; with no row at all, `p` has no anchor.
  - The scenario's spawns are placed before the kinds are derived (`WorldLoad.gd:60-100`). A
    mission's SPAWN actions come later and do not count.
  - On every shipped skirmish, tutorial and perf scenario the anchor is the Headquarters.
  - `GeneratedMatch._moved` centres a template's buildings on the start tile, so a generated
    match's anchors are the start tiles' centres.
- **The rule (option (a) of the plan, recommended).** In a cross match (`ore_mixed` 1), field `f`
  takes the harvest kind of the anchored player with the least `S_p(f)`.
  - `S_p(f)` is the sum, over `f`'s cells, of the Manhattan distance in milli from the cell's
    centre to `p`'s anchor (an int).
  - Equal sums go to the lower player number. No map a player sees has one: a data test (fixed
    maps) and `MapCheck` (generated maps) refuse a tie.
  - No anchored player at all (a hand-built World with factions but no spawns): `ore_mixed` 0 and
    every cell FOSSIL, the factionless rule.
  - Option (b) of the plan (not proposed) changes one clause: the one mirror pair of fields whose
    two sums are closest takes the kind of the seat each field is farther from.
- **Mirror and factionless matches:** unchanged. One kind on every cell, `ore_mixed` 0.
- **Fair by construction.**
  - A half turn, a transpose and a left-right mirror all keep Manhattan distances. The two anchors
    are partners under the map's symmetry: a data test checks this over every two-seat scenario
    and `GeneratedMatch`.
  - So `S_1(f) = S_2(m(f))` and `S_2(f) = S_1(m(f))` for a field `f` and its mirror `m(f)`, and the
    two go to opposite seats unless `S_1(f) = S_2(f)`.
  - A field that maps onto itself always ties, so it is refused, never resolved.
  - A seat swap (the `*_mirrored` scenarios) swaps every field's kind: the map with its kinds is
    the mirror image.
  - No size, side or grid condition is left. Any field shape works, and missions may use any.
- **Self-mirrored fields: none, so no fix.** Measured on `main` (f5e932bff) with a throwaway script:
  - `kestrel_flats`, `curlew_crags` and `heron_fords` (half turn), `perf_bases` (left-right) and
    `highland_showcase` (dev only, transpose): every field pairs with another field; none maps onto
    itself.
  - `tutorial_basics` and `tutorial_drills` are not seat-symmetric: each side has one field, nearer
    its own base, and no field has a mirror field. Fairness is not asked of a lesson.
  - The generator never makes one: `MapFeatures._free` refuses a field whose ring meets its
    mirror's, and `_ore` takes only a field strictly nearer the first start. On 180 generated maps
    (3 presets x 2 symmetries x 3 sizes x 10 seeds) no field ties and none maps onto itself.
  - The tie refusal guards future maps.
- **Each seat's own fields** under option (a): cells per field, at the mean Manhattan distance in
  tiles from the own Headquarters' centre to the field's cells.

  | Map | Seat 1 | Seat 2 | Least gap between the two seats' fields |
  | --- | --- | --- | --- |
  | `kestrel_flats` | 40: 12 at 12.5, 12 at 12.5, 16 at 45.0 | the same | 20 tiles |
  | `curlew_crags` | 44: 12 at 9.5, 12 at 9.5, 8 at 31.0, 12 at 32.5 | the same | 14 |
  | `heron_fords` | 40: 16 at 10.0, 12 at 12.5, 12 at 28.5 | the same | 16 |
  | `tutorial_basics` | 12 at 9.5 (Ironward, the player) | 12 at 4.5 (Facet) | 18 |
  | `tutorial_drills` | 12 at 13.5 (Ironward) | 12 at 6.5 (Facet) | 15 |
  | `perf_bases` | 24: 12 at 9.5, 12 at 15.5 | the same | 30 |
  | `highland_showcase` (dev) | 36: 12 at 9.0, 12 at 9.5, 12 at 30.5 | the same | 7 |

  - On the three skirmish maps each seat gets its two home fields and the middle field (or two on
    curlew) nearer it. The middle pair is nearly even on kestrel (45 against 49 tiles) and leans
    more on curlew and heron.
  - Before, the block chequer gave each seat the same number of cells, spread over every field
    (kestrel: 6 + 6 at home, 8 + 8 in the middle, 6 + 6 in the enemy's home fields).
- **The gap.** `ore_kind_gap_tiles = 6` in `data/rules.tres`: at least 6 empty tiles (Chebyshev
  distance minus 1) between any cell of one seat's field and any cell of another seat's field.
  - **Why 6:**
    - a HARVEST tap or Command looks `harvest_pick_milli` (3 tiles) round its point, and 6 is
      twice that, so no tap near one side's field reaches the other's;
    - at zoom 1 (0.75) six tiles are 384 (288) px along a screen axis, more than a 4-tile field's
      own width, so two fields read as two places;
    - every fixed map passes with no edit (least 14 on a map a player sees, 7 on the dev map);
    - 9 of the 180 generated maps have a smaller gap today (least 2), so few draws change (P826).
  - The tick never reads it. A data test checks the fixed maps, `MapCheck` the generated ones.
  - It is a `RulesDef` int, so it is a `RULE_SCALARS` entry (the coverage test,
    `tests/sim/test_world_hash.gd:91`) and in `defs_hash`.
- **Retired:** `ore_square_cells` (`RulesDef`, `World`, `RULE_SCALARS`), `WorldLoad.cell_kind`,
  `MapCheck.kinds_balanced` and the distance sum `D`. `defs_hash` moves once, in P825, for the
  retired and the new rule together.
- **Not hashed:** unchanged in principle.
  - `ore_kind` and `ore_mixed` are pure functions of `ore_cell` (map digest), the rows' owners,
    types and positions at load (the tick-0 state, hashed), the listed factions and
    `type_harvest_kind` (`defs_hash`).
  - They are decided once at load: a Headquarters that later dies changes nothing.
  - No `STATE_FORMAT` bump (it stays 11). The map digest does not move. No `MapDef` field is added.
- **Determinism:** int sums, a fixed labelling order, ties to the lower player, once at load. A
  replay and a resume (which replays the log from load, ADR 0042) derive the same kinds.
- **Cost:** at load only. One labelling pass over the ore cells (8 neighbours each) and one sum per
  field and anchored player. Nothing per tick, and no new per-tick allocation.
- **On screen:** a field is one look, oil, gas or brine, with one prop (§7).

*Superseded 2026-12-01 (the block chequer; §2 as amended 2026-11-30, kept as the record):*

> **Amended 2026-11-30 (Michael: clumps instead of the chequer; then "the chessboard is fine, just
> bigger").** The single-cell chequer is replaced by a **block chequer** of 2 x 2 cell squares on
> the map's own grid. The rest of the section (what is derived, the mirror and factionless rules,
> not hashed, determinism) is unchanged. The accepted text follows below as a superseded note.
>
> - **The rule.** `WorldLoad` writes `ore_kind` (a PackedByteArray, one per `ore_cell` entry) and
>   `ore_mixed` (0 or 1) after `_load_map`:
>   - The match's kinds are the distinct `harvest_kind`s of the harvester types in the scenario's
>     listed factions' rosters (unchanged).
>   - **Two kinds:** `ore_mixed = 1`. With `S` = the rule `ore_square_cells` (2), a cell at
>     `(col, row)` is FOSSIL when `(col / S + row / S) % 2 == 0` (integer division), the others
>     LITHIUM. The squares are aligned to the map's corner `(0, 0)`, not to each field. `S = 1` is the
>     superseded chequer.
>   - **One kind** (a mirror match, answer 2), or a scenario that lists no faction: unchanged,
>     `ore_mixed = 0` and every cell holds that kind (FOSSIL when none is listed).
> - **The data.** `RulesDef.ore_square_cells = 2` in `data/rules.tres`, a `RULE_SCALARS` entry, so in
>   `defs_hash`. It is a rule number, not a look number: it decides which cells a side may mine.
>   The name is confirmed (the lead, 2026-11-30).
> - **Why squares of 2, not 3** (measured on every fixed map with a throwaway script, P811 pins it):
>   - A field is 3 or 4 cells on a side. A 3 x 3 square fills most of a 12-cell field, so it splits
>     9/3 or 7/5 (two of kestrel's 12-cell fields 9/3, one 4 x 4 field 6/10, curlew's 4 x 2
>     field 2/6). Not a chequer, not fair.
>   - The map's grid only stays symmetric when the map's sides are multiples of `S` (below):
>     64, 56 and 32 are not multiples of 3.
> - **Why the map's grid, not one per field** (a grid anchored at each field's top-left corner):
>   - A half turn takes a field's top-left corner to its mirror's bottom-right corner. On a 4 x 3
>     field the third row is a half square, so the mirror field's half row lands on the other side
>     and its kinds differ: 16 of kestrel's 80 mirrored ore cells, 40 of curlew's 88 and 16 of
>     heron's 80 change kind.
>   - The lead's argument holds only when both sides of a field are multiples of `S` and the square
>     counts per side `nx + ny` are even (square `(bx, by)` goes to `(nx-1-bx, ny-1-by)`, parity
>     `nx + ny - 2 - (bx + by)`). It fails for every 4 x 3 and 3 x 4 field, and under a left-right
>     mirror (`perf_bases`) whenever `nx` is even (every cell of its 4 x 3 fields flips).
>   - The field grid needs a field labelling at load; the map grid is one expression per cell.
> - **Symmetry.** With `W x H` the map in tiles:
>   - **Half turn** `(c, r) -> (W-1-c, H-1-r)`: when `W % S == 0` and `H % S == 0`, square
>     `(bx, by)` goes to `(W/S-1-bx, H/S-1-by)`, so each cell keeps its kind exactly when
>     `W/S + H/S` is even.
>   - **Transpose** `(c, r) -> (r, c)` (square maps): the expression is symmetric in `col` and
>     `row`, so every cell keeps its kind on any size.
>   - **Left-right mirror** (`perf_bases`, not a `map_symmetry` value): needs `W % S == 0` and `W/S`
>     odd.
>   - Every fixed map passes: `kestrel_flats` 32 + 32, `curlew_crags` 28 + 28, `heron_fords`
>     30 + 30, `tutorial_basics` 18 + 18, `tutorial_drills` 16 + 16 squares, all even; `perf_bases`
>     54 wide, 27 squares, odd. The generator's sizes 48, 56 and 64 are square, so both of its
>     symmetries pass. Measured on the fixed maps: 0 of the mirrored ore cells change kind.
>   - So a seat swap changes nothing: a cell and its mirror hold one kind, and both seats' fields have
>     the same layout turned.
> - **Exact halves.** Any run of `2S` = 4 cells in a row or column holds 2 of each kind, wherever
>   it lies. So every rectangle with a side of 4 (4 x 2, 4 x 3, 4 x 4, 3 x 4) splits exactly, at any
>   position. Every field on every fixed map is such a rectangle and splits exactly (the table below).
>   - **Partial squares.** A 4 x 3 field cuts its squares at its edges. At an even start column and
>     row it holds two whole squares and two half squares: `OOLL / OOLL / LLOO`, that is 4 + 2 oil
>     and 4 + 2 salt cells. At an odd start column it holds one whole column of squares and two half
>     columns: `OLLO / OLLO / LOOL`, again 6 and 6. Every row of 4 is 2 and 2 either way.
>   - **Other sizes.** A rectangle's surplus is the product of its two sides' surpluses: 0 for a side
>     of 4 or 8, 1 for an odd side, 0 or 2 for a side of 2 or 6 (depending on where it lies). So a
>     3 x 3 field is 5/4, a 2 x 2 one 4/0 or 2/2, a single cell 1/0.
>   - **Odd and tiny fields.** The extra cell takes the grid's kind at its place. The rule is
>     symmetric, so the mirror field's extra cell takes the same kind, and a pair of odd fields
>     gives one kind 2 cells more over the map. The "at most 1 cell" slack is therefore never used:
>     **every field of a map a player sees splits exactly**, as §3's per-field income needs. The
>     fixed maps by a data test (P811), generated maps by `MapCheck` (P815), mission maps by their
>     data test (missions plan note). No shipped field has fewer than 8 cells.
> - **Fairness: distance sums.**
>   - The metric, per field and start: `D = sum of Manhattan distances (in tiles) from the start's
>     Headquarters centre to the field's FOSSIL cells, minus the same sum to its LITHIUM cells`.
>     Negative means oil is nearer. Ironward's own-minus-other sum is `D`, Facet's is `-D`; a seat
>     swap leaves `D` per field as it is (the symmetry).
>   - **The bound, proven** for a rectangle with a side of 4 (the argument for a 4-wide field; a
>     4-tall one is its transpose):
>     - every row holds 2 and 2, so the distances across the rows cancel;
>     - along a row, one start gives every row of one square row the same term `a`, and every row of
>       the next square row `-a`, with `|a| <= 4` (`|a| <= 2` at an odd start column);
>     - so `D = a x (rows in one square row - rows in the other)`: `|D| <= 4` for a 4 x 3 field,
>       0 for a 4 x 4 field, and 0 or up to 8 for a 4 x 2 field (0 when it starts on an odd row, as
>       curlew's two do).
>     - For a 12-cell field that is at most 0.67 tile per own cell. A 4 x 3 field at an odd start
>       column (3 x 4 at an odd start row) gives exactly 0 from a start whose centre lies outside its
>       4 columns (4 rows for 3 x 4); the other axis cancels. From a centre inside them, `|D| <= 2`.
>   - The superseded chequer gave 0 or 2 per field on the same maps; the field grid gave up to 32 per
>     map (curlew).
>   - Measured (Chebyshev distances in brackets where they differ):
>
>     | Map | Fields | Oil / salt per field | `D` per field from seat 1 | `D` per field from seat 2 | Map total, each seat |
>     | --- | --- | --- | --- | --- | --- |
>     | `kestrel_flats` | 12, 12, 16, 16, 12, 12 | all exact | -4, -4, 0, 0, +4, +4 | +4, +4, 0, 0, -4, -4 | 0 (-8) |
>     | `curlew_crags` | 12, 12, 12, 8, 8, 12, 12, 12 | all exact | 0, -4, -4, 0, 0, -4, +4, 0 | 0, +4, -4, 0, 0, -4, -4, 0 | -8 (-12) |
>     | `heron_fords` | 16, 12, 12, 12, 12, 16 | all exact | 0 on every field | 0 on every field | 0 |
>     | `tutorial_basics` | 12, 12 | 6/6 | +4, 0 | -4, 0 | +4 / -4 |
>     | `tutorial_drills` | 12, 12 | 6/6 | +4, -4 | -4, +4 | 0 |
>     | `perf_bases` (4 x 3, P812) | 12 x 4 | 6/6 | -4, +4, -4, +4 | +4, -4, +4, -4 | 0 |
>
>     A seat's home fields are its nearest ones: on `kestrel_flats` oil is nearer by 4 on both
>     seats' two home fields (Ironward's own nearer, Facet's farther, whichever seat), on
>     `curlew_crags` on one home field of each seat. This residual (at most 0.67 tile per
>     own cell) is accepted for now instead of a one-tile map edit (the lead, 2026-11-30; Questions).
> - **A square edge in every field.** Any run of 3 cells along a row or column crosses a square
>   edge, so every field with a side of 3 or more has side-by-side cells of both kinds inside it
>   (each fixed field has 6 to 10 such pairs). On a 4 x 3 field at an even start column and row the
>   edges run between its 2nd and 3rd columns and between its 2nd and 3rd rows: its middle four cells
>   each touch both kinds. A harvester on either cell of an edge has both kinds within one tile.
> - **Reach.** From any cell of any fixed field the nearest cell of each kind is at most 2 tiles away
>   (Chebyshev), inside `harvest_pick_milli` (3 000).
> - **Not hashed:** unchanged. `ore_kind` and `ore_mixed` are pure functions of `ore_cell` (map
>   digest), `map_cols`, the registered factions, `type_harvest_kind` and `ore_square_cells` (all
>   in `defs_hash` or the digest). No `STATE_FORMAT` bump; the map digest does not move.
> - **Determinism:** unchanged. Integers only, decided once at load, no randomness.
> - **On screen:** diamonds of 2 x 2 cells, 128 x 64 px at zoom 1 (96 x 48 at 0.75).

*Superseded 2026-11-30 (the chequer; §2 as accepted 2026-11-29, kept as the record):*

> - **The rule.** `WorldLoad` writes `ore_kind` (a PackedByteArray, one per `ore_cell` entry) and
>   `ore_mixed` (0 or 1) after `_load_map`:
>   - The match's kinds are the distinct `harvest_kind`s of the harvester types in the scenario's
>     listed factions' rosters.
>   - **Two kinds:** `ore_mixed = 1`. A cell with `(col + row) % 2 == 0` is FOSSIL, the others
>     LITHIUM.
>   - **One kind** (a mirror match, answer 2), or a scenario that lists no faction
>     (most unit-test Worlds): `ore_mixed = 0`, and every cell holds that kind (FOSSIL when none is
>     listed). The sim ignores kinds when `ore_mixed` is 0, so a factionless test World behaves
>     exactly as today whatever harvester it spawns.
> - **Not hashed** (as `Buildings.facing`, ADR 0033 §1): `ore_kind` and `ore_mixed` are pure
>   functions of the map's `ore_cell` (map digest), `map_cols`, the registered factions
>   (`faction_ids`) and `type_harvest_kind` (both in `defs_hash`).
>   - `WorldShape` lists them as derived map data with that reason. Its coverage test sees them.
>   - No `STATE_FORMAT` bump; the map digest does not move.
> - **Determinism.** Decided once at load from data the replay already names (the scenario path and
>   `defs_hash`), so a replay and a resume derive the same kinds. No new header field.
> - **The pattern: a chequer** (answer 3): exact halves on every shipped field (the
>   table), mirror-proof under both symmetries on even maps, and own cells interleaved, so neither
>   faction walks farther. On screen it is a diamond chequer of 64 x 32 px cells at zoom 1.

### 3. The yield doubles in a mixed match, so income per field is unchanged
**Amended 2026-12-01 (whole fields, §2): `ore_mixed_percent` 200 → 100.** The 200 % made up for
a side owning half of every field. With whole fields a side owns every cell of the fields nearer
its base, so 200 % would double what it mines near home. Measured on Kestrel Flats, seat 1 (seat 2
is the same):

| | Before (block chequer, 200 %) | Whole fields at 200 % | Whole fields at 100 % |
| --- | --- | --- | --- |
| Own cells | 40, in all six fields | 40, in its three fields | 40 |
| Stock in the fields nearer the seat | 20 cells x 40 x 25 = 20 000 cr | 40 x 40 x 25 = 40 000 cr | 40 x 20 x 25 = 20 000 cr |
| Stock over the whole map | 40 000 cr | 40 000 cr | 20 000 cr |
| Regrowth at most, the two home fields | 12 cells x 2 x 25 cr / 10 s = 60 cr/s | 120 cr/s | 60 cr/s |

- **The check the lead asked for:** 200 % on whole fields gives each side the same total over the
  map as before. But the stock moves from the fields near the enemy to the fields near home, so
  the income a side can reach doubles. 200 % is therefore not "unchanged"; 100 % is.
- **At 100 % it is exact on every map.** Every fixed field split in exact halves before, so a field
  of N cells gave its nearer seat N/2 x 40 = 20N units of ore, and gives it N x 20 = 20N whole. Each
  seat keeps exactly what it could mine from every field nearer it. It loses only its half of the
  fields nearer the enemy: 20 of kestrel's 40 own cells, the ones next to the enemy's base.
- A cross match then uses the rules' own numbers, like a mirror match (20, 20, +1).
  `ore_mixed_percent` and `apply_ore_yield` stay, as a no-op at 100, so P822 can tune it in data.
- The tutorials: the lesson field holds 12 x 20 = 240 units for the player, as its 6 own cells
  x 40 did.
- The balance harness proves it in Actions (P822, re-scoped); no session runs it.

*The 2026-11-29 text of §3 follows; its 200 % is superseded by the paragraph above.*

- **The new data** (`data/rules.tres`, `RULE_SCALARS`):
  - `ore_mixed_percent = 200`: a cell's stock and regrowth in a mixed match, as a percent of the
    rule values;
  - `ore_regrow_units = 1`: today's +1.
- **At load**, in a mixed match, `WorldLoad` writes the effective values into the World's scalars:
  - `ore_start` 20 → 40 and `ore_cell_max` 20 → 40;
  - regrowth +1 → +2 per cell on the same ticks (`tick % 150 == 0`);
  - a data test pins that each product with the percent is a multiple of 100.
- **In a mirror match** the values are the rules' own: 20, 20, +1.
- **The arithmetic, per field of N cells:**

  | | Today (any match) | Mixed, no change | Mixed at 200 % | Mirror |
  | --- | --- | --- | --- | --- |
  | Cells a side may take | N | N/2 | N/2 | N |
  | Stock at start | 20 x 25 x N = 500N cr | 250N | 40 x 25 x N/2 = 500N | 500N |
  | Regrowth at most | N x 25 cr / 10 s = 2.5N cr/s | 1.25N | N/2 x 50 / 10 s = 2.5N | 2.5N |

  Kestrel Flats, the first seat's two safe fields (24 cells):
  - today: 12 000 credits at the start and up to 60 credits/s regrowth;
  - mixed at 200 %: 12 own cells x 1 000 = 12 000 and 12 x 5 = 60 credits/s.
- **A tanker's trip is unchanged.** It mines `credits_per_ore` (25) every `harvest_ticks_per_ore`
  (3) ticks, and capacity stays 500 and 450. A cell now fills two Ironward loads, or two Facet
  loads with 100 left. The next own cell is a diagonal step away (1.4 tiles, against 1 today).
  *Amended 2026-11-30 (§2's block chequer): inside a square the next own cell is a side step away
  (1 tile, as today); from a square's last cell the next own square is a diagonal or two-tile step.*
  - Today's income is throughput-bound: two tankers draw about 50 credits/s against the safe
    fields' 60 credits/s of regrowth. So per-faction income is today's to within the trip's
    rounding.
  - The balance harness proves it in CI (P822); no session runs it.
- **What changes in play: no more denial by mining.** Today a player's tankers in a contested
  field take ore the enemy could have had. With two kinds each side mines only its own half, so
  competition for ore becomes competition for space and safety (raids on tankers and refineries
  stay). This follows from Michael's choice, and he confirmed it (answer 5).

### 4. Harvesters take only their kind
*Note 2026-12-01 (§2, one kind per field):* no code change. `_scan` still skips the other kind's
cells, and now those are whole fields. Two sides' tankers never share a field, and §2's
superseded "both kinds within one tile" spots are gone. An `apply_harvest` near the other side's
field finds no own-kind cell within `harvest_pick_milli` (3 tiles, under the 6-tile gap) and is
dropped, as today.

- `Harvest._scan` gains a kind argument. With `ore_mixed` 1 it skips cells of another kind; with 0
  it looks at every cell, as today. `Stat.ORE_SCANNED` still counts every cell looked at.
- `_pick`, `_resume` and the SEEK rescans pass the row's `type_harvest_kind`.
- `apply_harvest` scans once per distinct kind among the Command's harvesters, at most two. Each
  harvester takes the cell of its kind. A Command with no cell of any of its kinds within
  `harvest_pick_milli` is dropped, as today.
- MINE, RETURN and UNLOAD are unchanged.
- **Pathing, blocking and congestion:**
  - Ore cells stay passable at cost 10, so flow fields and lines do not change.
  - Two factions' tankers in one field stand on neighbouring cells 1 000 milli apart, against a
    contact distance of 900 (radius 450 each). Separation pushes as rarely as today's
    two-tankers-per-field case.
  - `harvest_reach_milli` (1 200) still covers a pushed tanker.
  - A tanker never targets the other kind's cell, so the two sides never queue for one cell.
- **Regrowth** is per cell: +`ore_regrow_units` (effective) up to the effective `ore_cell_max`.
  Full, half and dry stay per cell, by thirds of the effective cap.

### 5. What the view, the input and the AI get
*Notes 2026-12-01 (§2, one kind per field):*
- **Input:** no code change. A tap on the other side's field with only tankers selected finds no
  own-kind cell within reach, so it is a move, as on bare ground (`orders-tanker-field`). P828
  tests it.
- **AI:** own kind only. P814b's any-kind fallback is withdrawn: it would now aim the refinery at
  a field its tankers never take. If no own-kind cell is explored at the first PLACE, `_orient`
  latches the turns and leaves the ore aim unset. It tries the aim again at each later PLACE
  until an own-kind cell is explored: one pass over `ore_cells`, about 100 cells, only while it
  is unset. The "aim moves at most 2 tiles" notes below no longer apply. Row P827.
- **Hint:** P821 is withdrawn (answer 4); a field holds one kind.
- **Snapshot and PlayerView:** unchanged. `ore_kind` is whole per field.

- **Snapshot:** `ore_kind`, `ore_mixed` and the effective `ore_cell_max`. Fixes
  `GroundLayer.gd:266`, which would otherwise draw a mixed field's stages against 20.
- **PlayerView:** `ore_kind` beside `ore_cells`. It is static, public map data.
- **Input:** `OrderRules.ore_within` takes the selected tankers' kinds. A tap within reach of an
  own-kind cell with ore is a HARVEST. With a chequer there is always one within a tile.
  *Amended 2026-11-30: with 2 x 2 squares one is always within 2 tiles of any field cell (§2,
  "Reach"), inside `harvest_pick_milli`.*
- **AI:** `_orient` ranks only cells of its harvester's kind (its `AiDef.harvester_type`'s
  `type_harvest_kind`). The tie rule and the relief distance are unchanged. With a chequer the
  aim moves at most one tile. Nothing else in the AI reads ore. *Amended 2026-11-30: with 2 x 2
  squares the aim moves at most 2 tiles.* *Amended 2026-12-01 (P814b): own kind first; if no
  own-kind cell is explored at the first PLACE, the nearest explored cell of any kind, latched with
  the turn. A base may have seen only the other kind's corner of its field then, and an own-kind
  cell lies within 2 tiles of any field cell (§2, "Reach").*
- **Fog:** a cell's kind is terrain, known on sight like the field itself.

### 6. Maps and the generator
*Notes 2026-12-01 (§2, one kind per field):*
- **Fixed maps:** no edit. No field maps onto itself, each seat's own cells are equal on every
  symmetric map, and every map meets the 6-tile gap (§2's table).
- **The generator (P826):**
  - `MapFeatures._ore` takes a field only when it is nearer the first start by §2's sum as well as
    by ground distance, and when no other-seat ore lies within `ore_kind_gap_tiles` of it (its own
    mirror included). 6 of the 180 measured maps have a field where the two distances disagree,
    and 9 have a smaller gap; those draws are retried.
  - The odd snap and `kinds_balanced` go: they served only the chequer.
  - `MapCheck._ore_problems` refuses a tie, a field whose mirror is on the same seat, a gap under
    `ore_kind_gap_tiles`, and unequal own cells. The ground-distance list check stays.
  - `MapGen.VERSION` goes from 9 (`main` at c7c31bcd3) to 10, or to the next free version when P826
    merges. Older codes and replays of generated maps are refused, as with 8.
- **Mission maps:** any field shape. Fields go to the nearer anchor (§2). Different seats' fields
  keep the gap, and no field ties. The missions plan's note (P824) replaces the side-of-4 note.

- **Fixed maps:** no edit. Every field is already exact under the chequer (the table).
  *Amended 2026-11-30: still no edit. Every fixed field is a rectangle with a side of 4, so the
  block chequer splits it exactly too, and every fixed map meets §2's size condition. `perf_bases`'
  4 x 3 fields (P812) split 6/6 and keep their kinds under its left-right mirror (54 / 2 = 27
  squares, odd).*
  `perf_bases`' 3 x 3 fields become 4 x 3 in P812, the row that moves the perf goldens anyway.
- **The generator.**
  - The three presets set `ore_w = 4` and `ore_h = 3` in `data/mapgen/*.tres` (a transposed
    mirror is 3 x 4: still 12 cells and 6/6).
  - `MapCheck` refuses a field whose two kinds differ in count, and the draw is retried.
  - *Amended 2026-11-30 (§2's block chequer):* 4 x 3 stays. A side of 4 splits exactly at any
    position, so the presets need no other change and `MapCheck`'s refusal is a guard that a 4 x 3
    rectangle never trips. A preset data test requires `ore_w` or `ore_h` to be a multiple of
    `2 x ore_square_cells` (4); a 3 x 3 field could split unevenly, and a 4 x 2 one leans without the odd snap. The sizes 48,
    56 and 64 meet §2's symmetry condition under both symmetries (a data test). The generator snaps the 4-long
    side to an odd start tile, so `D = 0` from a start whose centre lies outside the field's 4-long
    span and `|D| <= 2` from one inside it (§2; the lead, 2026-11-30).
  - `MapGen.VERSION` 7 → 8 (`game/sim/mapgen/MapGen.gd:10`; 6 is P694c's, #799, and 7 the rock pockets', #807), because the generated maps change. If #807 has not merged when P815 lands, P815 takes the next free version and says so in its PR.
- **Impact of VERSION 8:**
  - A MapCode or saved spec of an older version is refused with `REFUSE_VERSION`, "made with another
    version of the game" (`MapGen.gd:11`, `:50-54`; `game/core/MapCode.gd:8`).
  - A replay of a generated map carries `map_version` in its header (`Replay.gd:36`) and is
    refused the same way.
  - A resume file from another `app_version` is dropped anyway (`game/core/ResumeStore.gd:6`).
  - Generated skirmishes are dormant until P698 (main's head commit, #792), so no player holds a
    code yet.
- **The look-only `field_kinds`** (oil or gas) stay. They choose how a field's FOSSIL cells are
  drawn; LITHIUM cells are always brine.
- **As built (P815, 2026-11-30).** `MapGen.VERSION` 8 (B11 and B13 ride 7, the rock pockets').
  The presets are 4 x 3; `MapCheck.kinds_balanced` counts a field's kinds through
  `WorldLoad.cell_kind` with `rules.ore_square_cells`, so the generator and the load use one rule;
  a field's 4-long side starts on an odd tile (`MapFeatures._ore`), mirror-safe under both
  symmetries (a test).
  - **Distance sums (the lead, 2026-11-30):** `D` is 0 for every start outside the span of a
    field's long side, as §2 proves. A start inside that span gives `D` = +-2 on 80 start-field
    pairs of the quality grid (57 4-wide fields with the start inside its columns, 23 3-wide with
    the start inside its rows): at most 0.17 tile per own cell, inside §2's bound of 4. Accepted;
    the test asserts 0 outside the span and `|D| <= 2` inside it.
  - **Outline ratchets (ADR 0055):** 4 x 3 fields on odd tiles fail the ore checks more often, so
    more seeds re-roll onto other landforms. Up against the rock pockets and B13: raised maps 61 to
    62, raised O4 161 to 185, raised O5 34 to 36, rock O4 72 to 79, rock O5 3 to 7, rock O3 109 to
    118 per mille. Accepted for now (the lead); they go on the follow-up that brings raised O4
    back under 161 with the outline-miss landform rule.

### 7. Art
*Note 2026-12-01 (§2, one kind per field):* a field shows one look.
- An Ironward field is oil or gas throughout (per `field_kinds`), with its pumpjack or wellhead.
- A Facet field is brine throughout, with its intake.
- So each field has one prop, on its cell nearest the field's middle. `FieldLayer` already does
  this: a field with no cell of a kind gets no prop of it (`game/view/FieldLayer.gd:21`). No view
  code changes.
- The two-prop clause below is superseded.
- The ground under a brine field stays the baked `ore` pieces. A white salt-flat ground under brine
  fields is a conditional row (P829), only if Michael's look gate asks for it.

- **Fields:** distinct cells of one field: dark oil pools (or gas crust, per `field_kinds`) beside
  white salt pans with pale blue-green brine.
  - **Pipeline:** the per-cell stage overlays stay hand SVG in `assets/art/svg/fields/`:
    `brine_full`, `brine_half`, `brine_dry`, drawn like today's oil and gas stages (`GroundAtlas`
    `FIELD_PATH`, `game/view/GroundAtlas.gd:13-17`).
  - The ground under every field cell stays the terrain kit's baked `ore` pieces
    (`assets/art/terrain/ore_*.png`, ADR 0053).
  - Each field gets a second prop, a ceramic brine intake, on its middle LITHIUM cell, beside the
    wellhead on its middle FOSSIL cell. In a mirror match only the one kind's art and prop show.
  - A later re-bake of the stages in the terrain bake is a lead option, not planned.
- **Facet's refinery becomes a lithium plant** (artgen SVG, `assets/art/models/renew/renew_refinery.tres`):
  - shallow evaporation pans in steps with white salt rims and stacks;
  - a rack of battery-cell cabinets with mint status lights;
  - a glass process hall in white ceramic and titanium;
  - the dock mouth kept at the exit cell, and ADR 0060's arm.
  - It keeps the faction's team share and KRITISK gates and the same-scene check. If Facet's
    buildings are baked later (P645-P647 after P659), this model is the input.
- **Facet's tanker becomes a brine collector** (artgen SVG, `renew_tanker.tres`, 16 directions):
  the long glass tank holds a pale, milky brine instead of a clear one. It passes the readability
  and key-band gates.
- **Ironward is unchanged** (oil and gas).
- **Legal:** salt pans, brine and battery racks are generic industry, drawn from our own models
  and SVG. No look from another game.

### 8. Names: display names change, ids stay
- **Ids that stay:** `renew_refinery`, `renew_tanker`, `harvester`, `refinery`, the terrain `ore`,
  `ore_cell`, `ore_amount` and the `harvest_*` rules. Why:
  - ids are in `type_ids` and `defs_hash`, the sheet file names and paths, every scenario,
    `AiDef.harvester_type` and about 40 test files;
  - a rename moves all of them for no player-visible gain.
- **What changes:** the `display_name` in `data/units/renew_refinery.tres:10` and
  `data/units/renew_tanker.tres:8`, and their dev-arena copies (`data/dev/arena/units/`).
  Display names are in `defs_hash` (`type_names`, `WorldShape.gd:55`), which moves.
- **"Tanker" stays the generic word** in help texts for both sides' harvesters (brine is a
  liquid).
- **Credits** stay the one resource in the HUD, the cargo bar (gold) and the result screen
  ("Credits harvested", `game/ui/ResultText.gd:42`). Nothing in shared UI says "oil" for Facet.
- **The names, chosen (answer 1).** Name screen: done 2026-11-29 by web search, as ADR 0032 did; no hit.
  - Refinery: **Salt Hall**. It belongs to Facet's "Hall" family beside the Crew Hall and the
    Motor Hall, and is short enough for the locked card's sash. ADR 0032's sash width is
    re-measured in P820.
  - Harvester: **Brine Runner**. It is the smallest change from Fuel Runner and says what it
    carries.
  - Neither is a unit or building name the architect knows from Command & Conquer, Red Alert,
    StarCraft, Warcraft, Age of Empires, Dune, Supreme Commander, Total Annihilation or Halo Wars.
    Michael's own screen decides. A hit sends P820 back to him for another name.
  - The other proposals, Brine Works, Cell Works, Brinecar and Salt Runner, are the fallbacks.

### 9. Texts to change (to Salt Hall and Brine Runner)
All of the following were found by a search of the repository:
- **`docs/GDD.md`:**
  - line 6, "harvest oil and gas";
  - lines 25-27, Facet's one line, which gains "extracts lithium brine for batteries";
  - lines 37-39, "Economy": mixed fields and the regrowth numbers;
  - line 55, the Refinery row: "Fuel Works", "Oil and gas drop-off";
  - lines 73 and 77, the Tanker row and the Fuel Runner note;
  - line 125, "Maps": "2 safe oil or gas fields";
  - line 297, "far oil fields".
- **`docs/HOW_TO_PLAY.md`:**
  - line 97, `orders-tanker-field`: "an oil or gas field";
  - line 115, `terrain-basics`;
  - line 121, `economy-oil-field`;
  - line 213, `factions-sides`;
  - line 263, `later-gas-fields`;
  - a new row for the salt pans, and one for "your tankers take only your side's cells".
- **`data/help/how_to_play.tres`:** lines 382-383, 455, 471-473, 479 and 893.
  - Line 479 says every tanker shows its bar "yours and the enemy's". That is already stale against
    UF1 (`HOW_TO_PLAY.md:122`, `TankerCargo.gd:13`). P820 rewrites it to match UF1: only your own selected tanker shows its bar (ADR 0060 answer 6).
- **The tutorial** (`data/tutorial/text_en.tres:95`): "tap the oil field". Basics plays Ironward
  (its scenario spawns `refinery`, `data/scenarios/tutorial_basics.tres:11,29`), so the line stays
  true. Only a Facet lesson would need new words; none exists.
- **The deploy tip** (`game/ui/menu/DeployCardText.gd:22`, "tanker") stays.
- **The tagline** (`game/ui/menu/MainMenuText.gd:36`, "Oil and gas against wind and sun") and
  Ironward's pitch (`game/ui/menu/MapSelectText.gd:41`) stay true.
- **Missions (ADR 0056, `data/missions/text_en.tres`):**
  - The Ironward lines that name oil (`docs/adr/0056-missions.md:770`, `:773`; `text_en.tres:40`)
    stay true.
  - Facet's chapter names no fuel or oil (`0056-missions.md:777-788`). No mission content is on
    `main` yet (`data/missions/` has `catalog.tres` and `text_en.tres` only). The mission rows that
    build maps must keep fields even (§6); a note goes in the missions plan.
- **Trophies (ADR 0054):** `harvested` is a credits stat (`docs/adr/0054-trophies-and-career-stats.md:113`,
  `game/meta/MatchSummary.gd:116`). No text change.
- **Credits and licences:** `assets/CREDITS.md` names the field SVGs (lines 21-23) and the Facet
  models by id (line 28). The new brine SVGs get rows; nothing else names the old names. The
  Licences screen names no asset.
- **Art docs and tests that pin the names:**
  - `assets/art/STYLE.md` (lines 54, 61, 837, 1445, 1481-1487, 2591, 2622 and the history
    tables);
  - `game/view/art_gallery.gd:67`;
  - `tests/art/test_art_gallery_units.gd:27`, `tests/art/test_renew_buildings.gd:32`,
    `tests/art/test_unit_models.gd:27`;
  - `tests/sim/test_defs_roster_renew.gd:168`, `:228`.
- **Accepted ADRs** (0023, 0032) keep their text; ADR 0032's sash rule is re-measured for the new
  names.

### 10. Tests and pins
*Note 2026-12-01 (§2, one kind per field):* the tests and pins of the new rule are in
`docs/plans/2026-12-01-separate-fields.md`. P825 re-pins the cross-match goldens under exception
36 (the list is in the plan) and no mirror-match golden; P826 re-pins the generator's version
digest. The P811 and P815 items below about halves, squares and `D` are superseded.

- **P811 (derive, no behaviour):**
  - every shipped map's fields are exact halves;
  - the chequer is invariant under each map's symmetry;
  - *amended 2026-11-30, the block chequer:* each cell's kind is `(col / S + row / S) % 2` with
    `S = ore_square_cells`; every fixed map meets §2's size condition for its symmetry (a data
    test over `data/maps/`, with `perf_bases` under its left-right mirror); every field has a
    square edge inside it; `ore_square_cells` moves `defs_hash` (named);
  - mirror and factionless rules;
  - `ore_kind` is in no hash list (scrambling it leaves `state_hash` equal);
  - `defs_hash` moves only through `harvest_kind` and `ore_square_cells`;
  - no state golden moves;
  - about 6 mutants.
- **P812 (behaviour), the goldens that move under the next free exception (31 on `main`):**
  - **What it proves:**
    - a harvester never takes another kind's cell in SEEK, resume, HARVEST or a rescan;
    - the effective values are 40, 40 and +2 in a mixed match and 20, 20 and +1 in a mirror;
    - per field, the own-kind stock and regrowth equal today's whole-field values;
    - two runs give the same hash;
    - a seat swap (`*_mirrored` scenarios) gives mirrored totals;
    - a mirror scenario's trajectory is unchanged.
  - **Pins that move:** every scenario with two factions' rosters, harvesters and ore. On `main`
    that is at least:
    - the `perf_bases` goldens (with its fields reshaped);
    - the seed-43 and cross smoke pins;
    - `tests/ui/tutorial/test_guide_view_only.gd`'s `GOLDEN_HASH` (Basics lists both factions,
      `tutorial_basics.tres:8-9`);
    - the resume and replay fixtures that pin a cross match.
  - The row lists every pin it moves in the PR body.
  - *Amended 2026-11-30:* the harvest tests' "both kinds within one tile" spot is a square edge
    (§2), on a 4 x 3 field between its 2nd and 3rd columns. The cross-match goldens move once, to
    the block chequer's trajectories (not the chequer's); mirror-match goldens do not move.
  - About 10 mutants: the kind skip removed, the parity changed to `col`, `ore_mixed` forced to 1
    or 0, the percent applied to one value only, the regrowth left at +1, `apply_harvest` with one
    scan.
- **P815 (generator):** the version digest test re-pinned for VERSION 8, and the fairness check
  over the digest seeds. *Amended 2026-11-30:* the fairness check is exact halves per field and
  per field from each start `D = 0` when the start's centre lies outside the field's 4-long span
  and `|D| <= 2` when inside (§2's metric, with the odd snap), plus the preset and size data tests (§6).
- **With ADR 0060's drive-out.** Its P791 bumps `STATE_FORMAT` (9, or 10 after ADR 0056's P701; two row columns), and its
  P791 and P796 re-pin under exceptions 10 and 32. P811 and P812 add no hashed state; P812's
  trajectory re-pin stays exception 31. Whichever of P812 and P796 merges second re-pins on top of
  the first, with the combined tree verified once before the push.

## Consequences
*Added 2026-12-01 (§2, one kind per field):*
- A field is one kind, and fields of different kinds stand at least 6 tiles apart, as Michael
  asked.
- Each side mines only fields on its own side of the map. Fights over fields are raids and denial
  by force: tankers, refineries and the fields' approaches. Mining can no longer race the enemy for
  a field.
- Fairness holds by construction on any symmetric map, for any field shape, with no grid, size or
  snap rule. A tie (a self-mirrored field) is refused.
- Income from each field near a seat is what it was (100 %); the seat's half of the fields near
  the enemy is gone. P822 measures what this does to match length and AI wins in Actions.
- Cross-match goldens move once more (P825, exception 36); mirror matches do not move.
- The first 2026-11-29 bullet below ("the same fields") is superseded.
- *Added 2026-12-02 (P825 follow-up, S1): what the kind layout reveals.* A field's kind names the
  seat whose anchor is nearer, so a player who sees a field of the other kind learns that the
  other-kind seat started nearer that field than it, and the set of such fields bounds where.
  - In a two-seat skirmish this tells nothing new: the maps are seat-symmetric and the enemy's
    start is the mirror of one's own, which the AI's estimate already assumes (`AiIntel`).
  - It can tell something on a map that is not seat-symmetric or has more seats (a mission,
    ADR 0056, or a later mode): the explored fields' kinds narrow down where the other side began.
    A mission that wants its enemy hidden should give that side no field near the player's path,
    or keep the match one kind.
  - What a player sees follows the fog: unexplored ground is drawn dark, and the AI ranks only
    explored cells (`AiEconomy._nearest_ore`). The snapshot and `PlayerView` carry `ore_kind` for
    every cell, as they carry `ore_cell`: static terrain. The view draws it and the AI ranks it only
    through the fog. One reader does not: a tanker tap (`OrderRules`) reads the tapped cell's kind
    whether it is explored or not, as it already reads whether ore lies there at all (P87). A tap
    into the dark with only tankers selected can therefore tell an own-kind field (HARVEST) from the
    other kind's (MOVE). It is the same small leak the tap has always had for ore itself; this note
    records it and changes nothing.

- Both sides keep fighting over the same fields, and every field is fair by construction.
- Income per side per field is today's, in cross and mirror matches alike. The balance harness
  confirms it in CI.
- Contested fields change character: no denial by mining. Raids remain.
- The sim gains one data field, one derived array, three rule ints (`ore_square_cells`, `ore_mixed_percent`,
  `ore_regrow_units`) and a kind test in one scan. The
  hash layout stays; goldens with cross harvesting move once.
- Facet's identity is consistent: green energy, lithium for batteries.
- *Amended 2026-11-30:* a field reads as a few oil squares and a few salt squares of 2 x 2 cells.
  Each side's cells come in patches, at the price of a residual distance difference of at most 4
  tiles per 12-cell field (§2), against at most 2 for the chequer.
- A field reads as a block chequer of black and white 2 x 2 squares. A player must learn that their side takes one
  colour (help text and tutorial line; P821's hint only if the look gate asks for it, answer 4).
- Generated map codes of version 5 stop working (none are in players' hands yet).

## Alternatives considered
*Added 2026-12-01 (§2, one kind per field):*
- **Option (b), a front pair** (the plan): the one mirror pair of fields whose seat distances are
  closest takes the kind of the seat each is farther from, so each side has one own field forward
  to fight over.
  - It keeps a field worth pushing for, but on `heron_fords` that pair sits 28.5 tiles from one
    base and 57.5 from the other: the forward field would lie inside the enemy's base area
    (curlew: 32.5 and 47.5).
  - Making (b) fair to play needs map edits on both, which move the map digest and the mirror-match
    goldens too.
  - Not proposed. It can be added later as one rule without breaking (a).
- **Halves, revisited:** still rejected, now because both kinds would stand in one field.
- **Seat positions in `MapDef`** (`seat_tiles`, or a per-field seat list): explicit, but a new
  `MAP_ARRAYS` entry moves the map digest and every golden, mirror matches too. The spawns already
  carry the seats into the hashed start state. Rejected.
- **Ground (walking) distance at load:** nearer to a tanker's real trip, but a search per seat at
  load and relief rules inside the kinds. The generator instead requires that the straight sum
  agrees with the walking distance (P826). Rejected.
- **The nearest tile instead of the sum:** ties more often (two fields equally near at one tile).
  Rejected.
- **Keeping 200 %:** doubles the income a side can reach (§3). Rejected, subject to P822.
- **A second terrain `brine` in the map rows** (the old fallback): it would fix in the map which
  seat is Facet, but seats swap between matches. Rejected.

- **Reflavour only** (Michael's first pick, replaced the same day): the same cells, Facet's art
  says lithium. No rule change, but Michael wants both kinds side by side.
- **Halves** (each field split into an oil half and a salt half): readable, but the half nearer a
  seat favours one side, and 3-wide fields do not split evenly. Rejected.
- **Stripes by column or row:** a half turn flips their parity on even maps, and 3-wide fields
  split 2:1. Rejected.
- **A second terrain `brine` in the map rows:** the kinds would be authored, but every map's rows,
  the terrain set's indexes and the map digest would change. The chequer gives the same result
  derived. Kept as the fallback if Michael wants hand-placed patterns.
- **Double the cells per field** instead of the yield: more area, more walking, and map rewrites.
  Rejected.
- **Double `credits_per_ore`:** a tanker would fill in half the time, so income would rise.
  Rejected.
- **Mirror matches mixed like any other** (half of every field dead): income halves once stock
  runs low. Rejected (answer 2).
- **Mirror matches mixed, with the dead half given to the second player's "other" kind:** unfair
  if both sides are one faction. Rejected.
- **Hashing `ore_kind`:** a `STATE_FORMAT` bump and every golden moved, for an array that the
  hashed inputs already determine. Rejected.

- *Added 2026-11-30, with the amended §2:*
  - **Organic clumps** (the first reading of "larger clumps"; patches grown from each field's
    corners): fair by construction, but per-field shapes and a field labelling at load. Dropped
    when Michael chose "the chessboard, just bigger".
  - **Squares of 3:** 9/3 splits on 4 x 3 fields, and 64-, 56- and 32-tile maps are not multiples
    of 3. Rejected.
  - **A grid per field** (anchored at each field's top-left corner): kinds change under the half
    turn on every 4 x 3 field and under `perf_bases`' mirror (§2). Rejected.
  - **A one-tile shift of the fields that start on an even column (or row),** so that every 4 x 3
    field gives `D = 0`: kestrel's 4 fields at (16, 4), (4, 16), (57, 44), (44, 57), curlew's 4 at
    (38, 6), (2, 12), (50, 41), (14, 47), and three of the four tutorial fields. It moves those maps' digests and
    every golden on them, mirror matches included, to remove at most 0.67 tile per own cell. Not
    taken for now (the lead, 2026-11-30): P822's income proof decides whether it becomes a row.
  - **A per-map grid offset** (squares anchored at `(1, 1)`): keeps the symmetry, but no single
    offset zeroes every field of curlew (its fields start on odd and even columns). Not taken.

## Questions for Michael
All answered on 2026-11-29 (above). The names were screened on 2026-11-29 (web search, no hit; plan, Still open). The look gates remain.

### Questions of 2026-12-01 (answered)
**Michael's answers (2026-12-01, relayed by the lead): (a), and a gap of 6.** Each field belongs to
the side whose base is nearer; at least 6 empty tiles between an oil or gas field and a salt field.
The questions as asked:
1. **Who owns the middle fields?** (a) Each field belongs to the side whose base is nearer, so
   your fields are all on your half and you fight by raiding the enemy's (recommended: simple,
   readable, no map edit, and the AI and the lessons need nothing new). (b) The middle pair is
   swapped: your one forward field lies on the enemy's half, and you must hold ground there to
   mine it (it needs map edits on Heron Fords and Curlew Crags). The lead may answer this if
   Michael leaves it to the lead.
2. **The gap:** at least 6 empty tiles between an oil or gas field and a salt field (recommended;
   every map already has 14 or more, and Michael sees it in P825's proof picture). A larger gap
   would make some generated maps redraw their fields more often.

*Superseded 2026-12-01:* answers 1 and 2 of 2026-11-30 below (the residual distance and the odd
snap) lapse with the chequer; 3 is replaced by `ore_kind_gap_tiles`; 4's look gate moves to P825.

### Earlier answers (the record)
Decided with the 2026-11-30 amendment (the lead, 2026-11-30):
1. **The residual distance difference** of at most 4 tiles per 12-cell field (§2's table) is
   accepted for now; no fixed map is edited. P822's income proof in Actions measures it; if a
   cross-match income gap shows, a map edit (Alternatives, the one-tile shift) becomes its own row.
2. **The generator snaps:** a generated field's 4-long side snaps to an odd start tile, so
   `D = 0` from a start outside the field's 4-long span and `|D| <= 2` from one inside it (P815,
   under `MapGen.VERSION` 8).
3. **The rule's name and home:** `ore_square_cells = 2` in `data/rules.tres` (`RULE_SCALARS`,
   `defs_hash`), not a code constant. Confirmed.
4. **The look:** Michael sees the 2 x 2 squares at P817's gate (a cross and a mirror match at
   zoom 0.75 and 1), and a proof picture before #810 merges. The proof picture: Michael said yes
   on 2026-11-30, so #810 may merge; P817's look gate still stands.
