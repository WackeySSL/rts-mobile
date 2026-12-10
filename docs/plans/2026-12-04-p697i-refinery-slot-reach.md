# Design note: where the AI can put its second refinery (P697i)

Date: 2026-12-04. Author: gameplay lane (s12), row P697i. Drafted on `claude/p697i-design`, folded
into the P697i PR. Every new number is marked **needs Michael's yes**. **Built: A′** (the lead's
choice, 2026-12-04); A″ runs as a measurement on a separate branch. It follows P697g (the refinery site by the tankers' walk) and the P697g+h probe (a separate
aim for the second refinery). Both are parked: they moved authored play and left the generated-map
tail as it was (reference branches `claude/p697g-refinery-walk` and `claude/p697gh-probe`).

## Problem
On generated maps a few sides place their second refinery far from any ore, or where no tanker
can walk to ore at all. P697g-0's report column ("Dock walk", ai-maps on main a4611d41f, size 56,
30 seeds) shows the tail at tick 7500, in tenths of a tile:

| Type | Sides' median | p90 | Max | Sides with no reachable dock |
|---|---|---|---|---|
| Open Plains | 54 | 90 | 144 | 2 of 60 |
| River Valley | 54 | 76 | 152 | 0 of 60 |
| Highlands | 48 | 130 | 468 | 0 of 60 |

Two cases are used throughout, both with the AI's own rules on main's tree (P697g changes neither
of them):
- **River Valley seed 3:** both sides' second refinery has no walk to own-kind ore.
- **Highlands seed 3:** both sides' second refinery walks 26.4 and 29.8 tiles to ore.

## Why the spiral can't reach a closer site
A scratch probe stopped each side at the tick its second refinery appeared and asked `Placement`
about every tile of the map for a refinery footprint, then took each tile's dock point
(`Harvest.dock_point`) and its walk to own-kind ore.

**Correction (2026-12-04, after building option A):** the probe ran the tick *after* placement, so
the refinery itself occupies the slot it took; "spiral slots OK now" therefore counts one slot too
few. A second probe checked the AI's own state: every second refinery below stands **on a spiral
slot** (slots 33, 39, 60 and 62) with `_misses` 0. **The dense fallback placed none of them.** The
spiral had one to four legal slots left, and its walk-blind order took one across water or a
ridge. Points 1 and 2 below and option A are corrected accordingly.

| Case | Chosen site's walk | Spiral slots OK now | Best OK spiral slot | Best OK tile anywhere | Best tile refused only by reach |
|---|---|---|---|---|---|
| River Valley s3, P2 | none | **0 of 64** | – | **0** (dock on ore) | 94 |
| River Valley s3, P1 | none | **0 of 64** | – | **0** | 94 |
| Highlands s3, P2 | 298 | **1 of 64** | 264 | **0** | 70 |
| Highlands s3, P1 | 264 | **0 of 64** | – | **0** | 70 |
| River Valley s1, P1 (control) | 116 | 2 of 64 | 76 | 24 | 0 |
| Open Plains s1 (control) | 68–72 | 2 of 64 | 60 | 0 | 0 |

Reasons over the whole 56 x 56 map at that tick (River Valley s3, P2): GROUND 2063, TOO_FAR 765,
OUTSIDE 220, OCCUPIED 5, **OK 83**.

What this says:
1. **The spiral is used up.** The base stands in a map corner (anchor (51, 2) or (2, 51)), so the
   spiral's 64 slots (stride 4, rings 1 to 4, at most 16 tiles out) fall off the map (OUTSIDE), on
   rough ground or water (GROUND), or under the first buildings. By the second refinery only one to
   four of them are still legal, deep in rings 3 and 4.
2. **The spiral's order then takes the first legal slot, not the one nearest the ore.** The slots
   are tried in ring order (P697g's walk order is parked), so the first legal slot left wins, with
   the ore on the other side of water or a ridge. The dense fallback is not reached: the spiral
   still answers OK within a cycle.
3. **Reach is not the limit.** There are already 80 to 120 legal tiles, and the best of them puts
   the dock on ore (walk 0) in both cases. The reach rule (`build_reach_tiles` 4) only matters
   for tiles further out, and those are not better here.
4. **The tries budget is not the limit either.** It only spreads the search over more thinks; the
   order is what picks the far tile.

So the generated tail is an ordering problem of the spiral itself when only a few slots are left.
The authored maps use the same spiral, so a fix must be kept off them by a condition.

## Options

### A. Rank the dense fallback's tiles by the dock walk (built, does not help)

A built alone placed the tail cases exactly as before, because the dense fallback is never reached
there (see the correction above). Its order is kept only for the search A′ starts; the plain
fallback (after a full cycle of spiral misses) keeps its ring order. With the walk order there too,
a corner base's first refinery moved on Highlands: seed 27 gained (harvested 3,000 → 31,500 a
side), but seed 30 lost (one side 24,750 → 8,100: its first refinery stood 150 ticks later at a
site whose field ran dry, and it never built a second). The AI knows little ore that early, so the
walk order is not used there.

When the refinery head reaches the dense fallback, order `_dense`'s offsets by the walk from the
dock point each would have to the nearest known own-kind ore cell, instead of ring by ring. The
walk is one multi-source walk from the known own-kind ore cells over `KnownGround`'s costs (the
ground the side knows), as P697g-0's measure takes it; the dock point is `Harvest.dock_point`.
Key: (reachable first, walk, ring order, offset index), all in the base's own frame, so mirrored
seats stay mirrored. Every other head keeps today's ring order. The `placement` budget per think is
unchanged: the order is made once per (head, own buildings placed), then tried 8 a think as now.

- **Authored openings:** untouched. The dense fallback is only reached after a full cycle of spiral
  misses, which never happens on the authored maps (`AiEconomy._dense`'s comment, P697b: every authored map's base is
  served by the spiral). The ai-maps authored rows and the balance suite must stay identical: that is the
  acceptance check, not a hope.
- **Cost:**
  - production code about 100–150 lines (`AiEconomy`), reusing P697g's pure cores (`KnownGround`,
    `Harvest.dock_point`, `ProductionSpawn.ring_walk`), which would come in with this row instead of
    P697g;
  - one walk per order (at most 3136 cells), at event cadence.
- **Risk:**
  - it fixes only the sides that reach the dense fallback. The probe's control cases (2 or 3 legal
    slots left) still go by the spiral;
  - a dense tile can lie far from the base (up to the spiral's reach, 16 tiles), so a refinery may
    stand where it is harder to defend. A cap on the HQ distance would be a new number.
- **No new number** in its simplest form.

### B. Scan the legal tiles for every refinery after the first
For the second and later refineries, skip the spiral: rank every tile within the spiral's reach by
the dock walk (as A), and try them in that order with the same budget.

- **Authored openings:** the second refinery moves on Curlew and Heron, as it did in P697g, so
  authored play and the seat and faction shares move. That is what parked P697g.
- **Cost:** as A, plus the order is made for every later refinery.
- **Risk:** higher: the gain on the control cases (River Valley s1: 116 against a best legal 24) comes
  with the authored moves.

### C. A smaller stride or more spiral slots
Change `place_stride_tiles` (4) or `spiral_slots` (64) for every base.

- **Authored openings:** every building moves on every map.
- **Risk:** highest, and it does not aim at ore at all: more slots near a corner still fall on rough
  ground. Not recommended.
- **New numbers** (stride, slots): **need Michael's yes**.

### A′. Leave the spiral when its legal slot has no walk to ore (no new number)
For a refinery head: when the first legal spiral slot's dock has **no walk** to any known own-kind
ore cell (-1), while some tile within the spiral's reach has one, do not take it; try the legal
tiles within the spiral's reach in A's walk order (dense set, ranked by the dock walk). Otherwise
the spiral places as today.
- **Fixes** River Valley s3 (unreachable). **Does not fix** Highlands s3 (reachable, 26–30 tiles).
- **Authored openings:** an authored refinery slot with no walk to ore would be a broken map; the
  merge guard (identical authored hashes) shows none moves.

### A″. The same, also when that walk is longer than a cap (one new number)
As A′, and also when the first legal slot's dock walk exceeds **`refinery_walk_cap`** (a new
number, **needs Michael's yes**; probe value 150, i.e. 15 tiles, in data/).
- **Fixes** both tail cases (264, 298 and -1 are all over 150). River Valley s1's 116 stays.
- **Authored openings:** the authored sides' dock walks at tick 7500 are at most 108 (ai-maps on
  main), so a cap above that should leave them alone; the merge guard proves it or the row stops.

## Recommendation and decision
**A″** was recommended, with the cap as a probe value until Michael says yes; A′ alone fixes only
one of the two cases. B and C move authored play and are not recommended. **The lead chose A′ for
this row** (no new number, and it fixes the robustness bug: a refinery its tankers cannot reach).
A″ ran as a measurement (`claude/p697i-cap-probe`, cap 150 as a probe value; kept as reference):
authored play, balance and missions stayed identical, but it added only 2 Highlands passes and
about 3 % harvested over A′, so it is parked and no number goes to Michael.

## Why P697g and P697g+h were parked
P697g ranked every refinery's slots by the tankers' walk; P697g+h kept the first refinery as on
main and gave the later ones their own aim (the nearest unserved own-kind field). Both moved the
authored maps' balance a lot and did not fix the generated tail. Balance, suite maps, Normal against
Normal, seeds 1-50 per map, per-mille shares (a timeout half to each side); main a4611d41f
(47342634015) → P697g (47342629288) → P697g+h (47344116268):

| Map | Seat bottom/top | Faction fossil/renew | Wins / timeouts | Same winner as main |
|---|---|---|---|---|
| Curlew | 380/620 → 400/600 → 440/560 | 280/720 → 420/580 → 580/420 | 50/0 → 46/4 → 34/16 | – → 32 → 15 |
| Heron | 450/550 → 590/410 → 580/420 | 670/330 → 290/710 → 760/240 | 29/21 → 37/13 → 36/14 | – → 14 → 20 |

ai-maps (size 56, 30 seeds), dock walk in tenths of a tile at tick 7500: passed / p50, p90, max /
sides with no reachable dock / sides short of 2 refineries; main (P697g-0's 47340662973, equal to
main on all 120 matches) → P697g (47340478518) → P697g+h (47344112631):

| Type | main | P697g | P697g+h |
|---|---|---|---|
| Open Plains | 14 / 54, 90, 144 / 2 / 7 | 14 / 54, 90, 144 / 2 / 7 | 17 / 54, 90, 120 / 2 / 7 |
| River Valley | 15 / 54, 76, 152 / 0 / 0 | 16 / 54, 80, 152 / 1 / 0 | 16 / 60, 80, 152 / 0 / 0 |
| Highlands | 13 / 48, 130, 468 / 0 / 4 | 13 / 48, 130, 468 / 0 / 4 | 14 / 44, 110, 468 / 1 / 4 |

The branches stay as reference: `claude/p697g-refinery-walk` and `claude/p697gh-probe`.

## Proof (Actions only)
- **Unit tests** (A′, `tests/ai/test_ai_refinery_no_walk.gd`): a refinery whose first legal spiral
  slot has no walk (water all round it, the River Valley s3 case) goes to a tile whose dock the walk
  reaches, while on open ground it takes that slot; a non-refinery head keeps the spiral and gets
  no dense order. The pure cores: `tests/sim/test_dock_point.gd` and `tests/sim/test_known_ground.gd`.
- **ai-maps** once on the head against main (a4611d41f), from P697g-0's columns:
  - "Dock walk" p90 and max per type (today 90/144, 76/152, 130/468);
  - sides with no reachable dock (today 2 on Open Plains);
  - sides short of 2 refineries by tick 7500 (today 7 on Open Plains, 4 on Highlands);
  - pass counts;
  - the authored rows: identical state hashes and lengths (the no-touch check).
- **Balance** (suite balance and suite maps) and **mission bots** once each: identical to main.
- The at-placement probe on River Valley s3 and Highlands s3: the second refinery's walk.

## Not in P697i
- Ranking toward mined-out ore: the AI ranks by the explored own-kind ore cells, and the view has
  no ore amounts, so a site can aim at a field already emptied (Open Plains seed 3: 17.8 tiles by
  the AI's measure, 54 to ore with ore left). The spiral does the same today; a follow-up on the log.
- Moving a refinery once placed.
- The second refinery's aim (P697g+h showed it does not help).
- Tanker assignment between fields.

## Row 150 (2026-12-09): the exit guard
The ai-maps probe of row 149 (Kestrel Flats seed 2, Normal vs Normal) had P1 place `renew_power` on
the only two-tile exit of a rock-walled corner pocket, after which no ground class walked from
either Headquarters to the other and both waves sat at `field_unreached`. Row 134's lane guard did
not see it (it reads the walk to ore, which the pocket still had).
- `AiDifficultyDef.exit_guard` (1 at easy, normal and hard; 0 in the frozen ai_4b copies): `AiEconomy`
  places no building other than a refinery where it would take the walk from the own Headquarters'
  ring to the enemy base estimate from some walk to none, for a ground class its faction's units
  have (`AiExitGuard`). Only a full cut counts; a longer walk passes (row 139's "lengthens by more
  than 2 tiles" reshuffled other matches and stays parked).
- The enemy base estimate is the mirror of the own Headquarters' ring under `map_symmetry`
  (`AiMemory.mirror`'s rule: half turn (W-1-x, H-1-y), transpose (y, x)); every player knows it, so
  the fog is not read. Costs are `KnownGround` (terrain and known buildings).
- The base walks and the corridor (the cells on a shortest walk) are made once per own building
  count; a footprint that touches no corridor cell leaves a shortest walk whole and is let through
  without a flood. The safety valve is row 134's: after a dense set's worth of refusals for one head
  it is placed where it can be.
- Tests: `tests/ai/test_ai_exit_guard.gd` (half-turn and transpose rigs, off, valve, cache).

## Row 152 (2026-12-10): the exit guard's cache key
Row 150 kept the base walks and the corridor per (own building count, anchor), so a building of
another owner newly seen or last seen on the corridor left a stale corridor: a cut it adds could be
missed, or a flood run for a walk that is already gone. The key now also holds the count of other
owners' known buildings (seen rows with a footprint plus other owners' last-seen records, counted
once per view). It is still a count, not a layout, as row 134's lane is. Test:
`test_a_newly_seen_building_on_the_corridor_makes_the_base_again` (a player 2 plant filling the gap
makes the base again; the plant in the gap is then no longer refused, as no walk is left to cut).
