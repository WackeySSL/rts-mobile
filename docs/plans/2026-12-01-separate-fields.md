# Plan: separate fields, one kind per field

Date: 2026-12-01. Author: architect, row P824, on branch `claude/separate-fields-plan` (base `main`
at c7c31bcd3; measured on f5e932bff, and nothing between the two touches fields, the sim's ore
code, the generator or the AI's site choice). Decision: ADR 0061 as amended 2026-12-01
(`docs/adr/0061-oil-and-lithium-fields.md`: §2 superseded, notes in §3-§7, §10, Consequences,
Alternatives, Questions).

Rows P824-P829. P823 is the exit plan's conditional jamb row, and P830-P849 were taken in parallel
(the pumpjack, the radar plan), so this plan starts at P824 and has six numbers. The exit plan's
P822 (income proof) is re-scoped here, and its P821 (hint) is withdrawn (dated note in that plan).
Exception 36 is claimed here (35 is SEAT2's, 34 the HQ vehicle's).

## Goal
Michael, 2026-12-01: "olie/gas og salt/lithium. jeg har besluttet at de ikke må stå sammen, det er
for underligt og unaturligt." In English: oil/gas and salt/lithium must not stand together; it is
too strange and unnatural. So:
- a field is all one kind;
- fields of different kinds never touch, and keep a gap of `ore_kind_gap_tiles` (6) empty tiles;
- seat fairness by construction;
- each side's income from the fields near it is unchanged;
- mirror matches are untouched.

## What was measured (throwaway scripts, not committed)
- **Fixed maps.** 8-connected `o` fields, mirror under each map's symmetry, Manhattan sums from each
  Headquarters' centre:
  - no field maps onto itself on `kestrel_flats`, `curlew_crags`, `heron_fords` (half turn),
    `perf_bases` (left-right) or `highland_showcase` (dev, transpose);
  - `tutorial_basics` and `tutorial_drills` are not seat-symmetric at all: one field per side,
    nearer its own base;
  - per seat: equal own cells on every symmetric map (kestrel 40, curlew 44, heron 40, perf 24,
    showcase 36); the per-field distances are in ADR 0061 §2's table;
  - the least gap between the two seats' fields is 20 / 14 / 16 tiles on the three skirmish maps,
    18 and 15 on the tutorials, 30 on `perf_bases` and 7 on the dev showcase.
- **Generated maps.** 180 maps (3 presets x 2 symmetries x 3 sizes x 10 seeds of the fairness
  grid's formula), headless:
  - 0 ties and 0 self-mirrored fields;
  - equal own cells per seat on all 180;
  - 6 fields where the straight sum and the ground distance name different seats;
  - the least cross-seat gap is under 6 on 9 maps (least 2) and under 8 on 17.
- **No fix is needed for self-mirrored fields:** there are none. The tie refusal (data test and
  `MapCheck`) guards later maps; a map author who trips it moves the field off the axis or splits
  it into two fields, at least the gap apart.

## Decisions proposed (ADR 0061 §2-§7, as amended 2026-12-01)
1. **Rule (option (a)):** in a cross match each field takes the harvest kind of the anchored
   player with the least summed Manhattan distance (milli) from the field's cell centres.
   - The anchor is the player's first spawned building row (its footprint centre), else its first
     spawned row.
   - Ties go to the lower player and are refused on every shipped map.
   - No anchor at all: `ore_mixed` 0, every cell FOSSIL.
2. **Why spawns and not the map:** fixed `MapDef`s hold no seat positions. A new `MAP_ARRAYS` field
   would move the map digest and every golden, mirror matches included. The spawns are already
   in the hashed start state, and `GeneratedMatch` centres them on the start tiles.
3. **Gap:** `ore_kind_gap_tiles = 6` in `data/rules.tres`. A `RULE_SCALARS` int (the coverage test
   requires every `RulesDef` int there), read only by the fixed-map data test and `MapCheck`.
4. **Yield:** `ore_mixed_percent` 200 → 100 (also in `data/dev/arena/rules.tres` and
   `data/dev/arena/arena_4b/rules.tres`).
   - At 200 % the map total per side is unchanged, but the stock moves to the fields near home,
     so the income a side can reach doubles (kestrel: 40 000 cr against 20 000, 120 cr/s against
     60).
   - At 100 % each seat gets exactly what it could mine before from every field nearer it (N/2 x 40
     = N x 20) and loses its half of the fields near the enemy.
5. **Retired:** `ore_square_cells`, `WorldLoad.cell_kind`, `MapCheck.kinds_balanced`, the
   generator's odd snap and the distance sum `D`.
6. **Hashes:**
   - `ore_kind` and `ore_mixed` stay unhashed (pure functions of the map digest, the tick-0 rows,
     the factions and `defs_hash`);
   - **no `STATE_FORMAT` bump** (stays 11);
   - the map digest does not move;
   - `defs_hash` moves once (P825: one rule out, one in, a data value changed);
   - **`MapGen.VERSION` 9 → 10** in P826 (generated maps change), not in P825 (P825 changes no
     generated output; the version digest test proves it).

## Contest: two options for the lead
Separate fields mean a side never mines the other's fields, so fights over fields become raids and
denial by force.
- **(a) Nearest seat (recommended).** A field takes the kind of the seat it is nearer to.
  - Your fields are all on your half. The middle pair splits one each: nearly even on kestrel (45
    against 49 tiles), leaning more on curlew and heron.
  - You fight by raiding the enemy's middle field and defending yours.
  - It is one expression, readable to a player ("the fields on your side are yours"), needs no map
    edit, and the AI, the tutorials and the missions need nothing new.
- **(b) A front pair.** As (a), but the one mirror pair whose two seat sums are closest takes the
  kind of the seat each field is farther from, so each side has one own field forward.
  - One data int, `ore_front_pairs` (0 or 1), and about 15 more lines in P825.
  - It keeps a field worth pushing for, and on kestrel it fits (49 against 45 tiles).
  - On heron the pair sits 57.5 tiles from its owner and 28.5 from the enemy, inside the enemy's
    base area; curlew's pair sits 47.5 from its owner and 32.5 from the enemy. (b) needs map edits
    there, which move those maps' digests and their mirror-match goldens (against constraint 3).
  - The AI would need a forward-refinery rule to use it.

**Recommendation: (a).** It meets every constraint with no map edit, and (b) can be added later as
one rule if P822 shows passive play. Michael's question 1 asks him to confirm (or leave it to the
lead).

## Affected modules
| Area | Files | Rows |
| --- | --- | --- |
| Sim (load) | `game/sim/WorldLoad.gd` (`derive_ore_kinds`, labelling, anchors; `cell_kind` removed), `World.gd`, `WorldShape.gd` (`RULE_SCALARS`), `defs/RulesDef.gd` | P825 |
| Generator | `game/sim/mapgen/MapCheck.gd` (`kinds_balanced` removed in P825; seat and gap checks in P826), `MapFeatures.gd` (`_ore`, `_free`, `_odd`), `MapGen.gd` (`VERSION`) | P825, P826 |
| Data | `data/rules.tres`, `data/dev/arena/rules.tres`, `data/dev/arena/arena_4b/rules.tres` | P825 |
| AI | `game/ai/AiEconomy.gd` (`_orient`, `_nearest_ore`) | P827 |
| View | `game/view/FieldLayer.gd` (comments only: one kind, one prop per field) | P828 |
| Input | none (`OrderRules` already filters by kind); a test | P828 |
| Texts | `docs/HOW_TO_PLAY.md` (`economy-brine-field`, `orders-tanker-field`), `data/help/how_to_play.tres` (the same ids), `docs/GDD.md` "Economy" and "Maps", `assets/art/STYLE.md` "Fields" | P828 |
| Kernels | none: no kernel reads ore (ADR 0061 Context) | - |

No new Command and no Command change. Harvest (`game/sim/Harvest.gd`) does not change: its kind
filter works on whole fields as it did on cells.

## Test plan (all headless)
- **Fixed maps (P825, `tests/sim/test_ore_kinds.gd` rewritten):**
  - per map and scenario, each field's kind is one value and the expected one;
  - a seat swap (`*_mirrored`) gives the mirror image of the kinds;
  - no field ties and none maps onto itself;
  - the anchors of every two-seat skirmish and perf scenario are partners under the map's
    symmetry;
  - own cells per seat are equal on every symmetric map;
  - the cross-seat gap is at least `ore_kind_gap_tiles` on every map a player sees;
  - the tutorials' lesson field is FOSSIL and the enemy's LITHIUM;
  - mirror and factionless rules, and a no-anchor World, give `ore_mixed` 0;
  - scrambling `ore_kind` leaves `state_hash` equal;
  - `defs_hash` moves with `ore_kind_gap_tiles` (named).
- **Harvest and yield (P825, `test_harvest_kinds.gd`, `test_ore_yield.gd`):**
  - a tanker never takes the other side's field in SEEK, resume, HARVEST or a rescan;
  - a cross match's effective values are 20, 20 and +1;
  - per seat, the stock of its own fields equals the pre-P825 own stock of the fields nearer it
    (kestrel 20 000 cr);
  - two runs give one hash;
  - a mirror scenario's trajectory hash equals its value on `main` before P825 (pinned first, in
    the same PR, so the proof is in the diff).
- **Generator (P826, `tests/sim/mapgen/test_mapgen_fairness.gd` rewritten):** on the grid,
  - 0 ties and 0 self-mirrored fields;
  - mirror fields on opposite seats;
  - gap at least 6;
  - load seat = ground-distance seat;
  - equal own cells;
  - a `GeneratedMatch` World's anchors are partners and its kinds match `MapCheck`'s seats;
  - `MapCheck` refuses a planted tie, a planted short gap and a planted same-seat mirror;
  - the version digest test re-pinned.
- **AI (P827, `tests/ai/test_ai_economy_kind.gd`):**
  - an explored other-side field is never the aim;
  - with no own cell explored, the aim stays unset and is taken at the first later PLACE that sees
    one;
  - mirrored seats pick mirrored cells, in the reflected frame too.
- **View and input (P828):**
  - `tests/view/test_field_kinds.gd`: on a kestrel cross match in both seat orders, every field
    draws one look and exactly one prop (pumpjack, wellhead or intake);
  - `tests/input/test_harvest_orders.gd`: a tap on the other side's field with only tankers is a
    move.
- **AI-vs-AI and balance:** GitHub Actions only (P822 re-scoped).

## Exceptions for re-pins
**Exception 36 (this plan).** P825 only, plus P827 if it moves anything. Each re-pin lists its pins,
old and new, in the PR body. Only cross-match entries may move: the pins P812 and P814b moved
(trajectories with both factions' harvesters on a map with ore):
- `data/dev/perf_gate.tres`, `tests/perf/support/perf_bounds.gd`, `tests/perf/test_perf_bounds.gd`
  (`perf_bases`, `perf_ai`, `perf_ai_4b`);
- `tests/smoke/test_smoke_run.gd`: the cross seeds' hashes and drop triples;
- `tests/ui/tutorial/test_guide_view_only.gd` `GOLDEN_HASH` (Basics lists both factions);
- `tools/capture/demos/push_short.tres` and `curlew_crags_overview.tres` (`golden_hash`,
  `tests/tools/test_demo_golden.gd`);
- `tests/sim/mission/test_mission_no_drift.gd`, `tests/sim/test_base_arena_data.gd`,
  `tests/sim/test_base_arena_strikes.gd`, `tests/sim/test_relief_flat_maps.gd`,
  `tests/ai/test_ai_map_stall.gd`, `tests/ai/test_ai_production_scout.gd`,
  `tests/view/test_life_budget.gd`.

A pin of a mirror scenario (`*_fossil_mirror`, `*_renew_mirror`) or of a factionless World that
moves is a bug, not a re-pin. P826 re-pins only the generator's version digest and generated-map
pins (named in its PR), outside exception 36.

## Rows
Each row is one PR under about 400 production lines (tests, fixtures and docs do not count).

| Row | Owner | Depends | What | Prod. lines | Tests, goldens, gates |
| --- | --- | --- | --- | --- | --- |
| P824 | architect | - | **Docs:** this plan; the ADR 0061 amendment of 2026-12-01; dated notes in ADR 0017 §5, ADR 0018 §3, ADR 0055 §12, the missions plan and the exit plan (P821 withdrawn, P822 re-scoped). The ROADMAP row is the lead's. | 0 | 1 docs lens |
| P825 | gameplay-dev | P824; the lead's contest choice (a or b) | **Whole fields at load:** `derive_ore_kinds` labels fields (8-connected, ascending `ore_cell`), takes the anchors, gives each field the nearest anchored player's kind (option (b) adds `ore_front_pairs`); no anchor gives `ore_mixed` 0. Retire `ore_square_cells`, `cell_kind`, `kinds_balanced`; add `ore_kind_gap_tiles` 6; `ore_mixed_percent` 100 in the three rules files. Update the tests that name the retired symbols (`test_harvest_orders.gd`, `test_field_kinds.gd`, `test_world_hash.gd` count, `test_defs*.gd`, `test_world_v1.gd`, `test_world_scenario.gd`, and the chequer cases of `tests/sim/mapgen/test_mapgen_fairness.gd`; generated output does not change, the version digest test proves it). | ~120 | Test plan "Fixed maps" and "Harvest and yield"; exception 36 re-pins; about 10 mutants (tie to the higher player, Chebyshev sum, last building as anchor, rows-only anchor, 4-connected labelling, the farther seat, the mission spawns counted, the no-anchor case left mixed, the percent left at 200, the gap rule off by one); **Gate: Michael** (look, below) before merge; balance in Actions after merge (P822) |
| P826 | gameplay-dev | P825 | **Generator, seats and gap:** `_ore` takes a field only when it is nearer the first start by the straight sum as well as by ground distance, with no other-seat ore (its mirror included) within the gap; the odd snap goes; `MapCheck._ore_problems` refuses ties, same-seat mirrors, short gaps and unequal own cells; `MapGen.VERSION` 10 (or the next free one). | ~80 | Test plan "Generator"; version digest re-pinned; the outline and quality ratchets measured and listed in the PR (the redrawn fields move some seeds); about 6 mutants; no balance run |
| P827 | ai-dev | P825 | **AI, own fields only:** `_orient` ranks own-kind cells only; P814b's any-kind fallback is withdrawn; with no own cell explored, the turns latch and the ore aim is retried at each later PLACE until set. | ~30 | Test plan "AI"; no golden expected to move (under (a) no fixed map shows a base the other side's field before its own); any moved pin under exception 36; AI-vs-AI in Actions with P822 |
| P828 | touch-ux-dev + lead (texts) | P825 | **View, input and texts:** `FieldLayer` comments (one kind, one prop per field); the view and input tests; `economy-brine-field` rewritten (an Ironward field is oil or gas with a pumpjack or wellhead, a Facet field is salt pans throughout with an intake, never side by side), `orders-tanker-field` (a tap on the other side's field moves the tankers), `how_to_play.tres`, GDD "Economy" and "Maps", STYLE.md "Fields". | ~10 + texts | Test plan "View and input"; 2 review lenses (code) |
| P829 | art-director | P825's look gate | *Conditional:* **salt-flat ground under a brine field** (a white crust instead of the dark ore ground), only if Michael asks for it at the gate. | ~0 + art | `test_field_art.gd`; **Gate: Michael** |
| P822 (exit plan, re-scoped) | qa-engineer | P825, P827, P796 | **Income proof** in Actions: cross and mirror sets on the three maps, seeds as before; per seat, credits harvested by fixed ticks against the pre-P825 baseline (a run on c7c31bcd3) and against the mirror sets; ADR 0033's top-share band; match length; the ROADMAP box. If cross income falls more than the far halves explain, the lead tunes `ore_mixed_percent` in data. | ~40 | CI report; lead |

## Look gate (P825, before it merges)
P825 changes what is drawn: `FieldLayer` already draws one look and one prop for a one-kind field,
so no view row has to land first. The look gate therefore sits on P825, and P828 cannot merge
before it either.
- **The proof picture:** `skirmish_kestrel_flats` (Ironward seat 1, Facet seat 2), landscape, at
  zoom 0.75 and 1. It shows a seat's two home fields and the middle pair: oil and gas fields with
  their pumpjack or wellhead on one side, salt fields with their intake on the other, and the gap
  between the middle pair.
- **Also:** the same view of `skirmish_kestrel_flats_mirrored`, to show the seat swap, and one
  still of a mirror match, to show it is unchanged.
- Made from P825's branch with `tools/capture/` or on the web preview; Michael says yes before
  P825 merges.
- A "no" on the gap sends it to question 2; a "no" on the salt ground triggers P829.

## Order and lanes
- P824 (this PR) → P825 (after the lead's contest choice and Michael's look gate).
- Then P826, P827 and P828 in parallel; they touch different files.
- P822 last (after P825 and P827; P796 as before).
- P829 only if asked.
- **Interactions:**
  - P826 and P825 both touch `MapCheck.gd`, so P826 starts from P825's merge.
  - P825 and any open row that re-pins exception 34 or 35 goldens: whichever merges second
    re-pins on top, with the combined tree verified once before the push.
- **Critical path:** P824 → contest choice → P825 (+ look gate) → P822.

## Tutorials and missions
- **Tutorials:** `tutorial_basics` and the three drills (`tutorial_strikes`, `tutorial_support`,
  `tutorial_air` on `tutorial_drills`) are cross matches: the player is Ironward (seat 1) and the
  enemy Facet (seat 2).
  - The lesson field is nearer the player, so it becomes oil throughout (its `field_kinds` entry is
    oil), and the enemy's field becomes brine.
  - "Tap the oil field" (`data/tutorial/text_en.tres:95`) stays true. The lesson field holds the
    same 240 units of ore for the player (12 x 20, against 6 x 40).
  - The guide's `GOLDEN_HASH` re-pins (exception 36). No lesson text changes.
- **Missions (ADR 0056):** no mission content is on `main`. Both chapters are cross matches (each
  side plays against the other faction). The missions plan's note (P824) replaces the side-of-4
  rule: any field shape, fields go to the nearer anchor, different players' fields keep the gap,
  and no tie. The mission data test checks both.

## Risks
- **Passive play:** with no shared field, the middle can matter less. P822 measures match length
  and AI wins in Actions; option (b) is the prepared lever.
- **Lower total stock:** a side's own stock over the map halves (its far halves are gone). Long
  matches may run dry sooner; P822 shows it, and `ore_mixed_percent` is the data lever.
- **Anchor choice in odd scenarios:** a scenario whose first building of a player is not its base
  (a perf or test fixture) would assign fields oddly. The anchor-partner data test covers every
  shipped two-seat scenario; missions carry their own data test.
- **Generator acceptance:** the gap and the seat agreement redraw a field on about 5 % of maps,
  which can move the outline ratchets (ADR 0055); P826 measures and lists them.
- **The salt fields' ground:** a whole brine field on the dark ore ground may read wrong; the look
  gate decides, and P829 is ready.

## Questions for Michael (answered 2026-12-01)
**Michael's answers (2026-12-01, relayed by the lead): (a) nearest seat, and a gap of 6.** P825
builds option (a) with `ore_kind_gap_tiles` 6; `ore_front_pairs` (option (b)) is not built.
The questions as asked:
1. **Who owns the middle fields?** (a) The side whose base is nearer: your fields are all on your
   half, and you fight by raiding the enemy's (recommended). (b) The middle pair is swapped, so
   your one forward field lies on the enemy's half and you must hold ground there (it needs map
   edits on Heron Fords and Curlew Crags). If Michael leaves it to the lead, the lead decides.
2. **The gap:** at least 6 empty tiles between an oil or gas field and a salt field
   (recommended). Every map a player sees already has 14 or more, and he sees it in P825's
   picture. A larger gap makes generated maps redraw fields more often.
