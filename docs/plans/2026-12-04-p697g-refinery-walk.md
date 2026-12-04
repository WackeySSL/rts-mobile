# Design note: the AI's refinery site by the tankers' walk (P697g)

Date: 2026-12-04. Author: gameplay lane (s12), row P697g, on branch `claude/p697g-design` (base
`main` at 8b477d7a0, with P697e). A design note only: no code, no tuning numbers. One choice is
marked as **needs Michael's yes**.

## Problem
`AiEconomy._place` orders the refinery head's spiral slots with `_nearest_first`: the straight
distance from the footprint's centre to the aim ore cell `_ore` (the nearest explored own-kind
cell, already symmetric between seats). The sim then turns the refinery's dock toward the map
centre (`Buildings.facing`) and, since P697e, falls back to the first passable ring tile when the
dock tile is blocked (`Harvest._dock`).

So the AI picks by the building, but the tankers walk from the dock. On generated maps a slot near
the ore can:
- turn its dock away from the ore;
- or put the dock behind water, cliffs or the base's own buildings.

Every trip then walks round. P697d's probes and the P697f-2 analysis showed that cost:
- before P697e, tankers sat with full loads (Open Plains seeds 18 and 25);
- with P697e, a Curlew Crags tanker needs about 120 ticks a trip from the ring tile, against
  about 270 round the blocked side.

## What each option keeps
- The placement check, the resume index, the tries budget and the dense fallback stay as they are.
  Only the order in which slots are tried changes.
- Mirrored seats must rank mirrored slots alike. Slots are numbered in the base's own frame
  (`_turns`, `_reflect`), so any key that is itself mirror-invariant, with ties to the slot index,
  keeps the seat symmetry.
- The AI reads the World only through `PlayerView` (ADR 0020 §1).

## Options

### A. Rank by the walk from each slot's dock point (recommended)
For each slot:
1. Compute the dock point the sim will use there: facing from the footprint's centre, then the
   dock offset turned to that facing, then P697e's ring fallback (counter-clockwise when
   `walks_back`).
2. Look up `W[dock point]`, where `W` is one Dijkstra **from `_ore`** over the harvester class's
   terrain costs. It uses ReliefFacts' steps (10 straight, 14 diagonal, no corner cutting). Every
   footprint the player knows counts as blocked (own rows, seen rows, ghosts: `PlacementKnown`'s
   input).
3. Order by the key (reachable first, `W`, straight distance, slot index).

- **One source of truth.** The core of `Harvest._dock` becomes a pure static
  (`Harvest.dock_point(origin, size, facing, dock offset, back, passable)`). The sim calls it with
  the World's passability and the AI with the view's, so the two can't drift. A new
  `PlayerView.walk_from(cell, move_class)` returns a copied distance array (-1 where no walk).
- **Cost:**
  - one Dijkstra per (refinery head, aim, own buildings placed): at most 64 x 64 = 4096 cells,
    8 neighbours each;
  - plus a ring walk of at most 2(w + h) + 4 tiles per slot;
  - all inside a think, at event cadence, with no sim cost per tick.
- **Recompute:** the existing `_ore_order` cache is keyed on (head type, `_ore`, own buildings
  placed). A building that blocks a dock or the walk rebuilds the order at the next refinery
  search.
- **Risk:**
  - medium code size: about 150–250 lines of production code;
  - the sim refactor must leave every golden unchanged;
  - authored AI play moves, which the lead lifted for this row;
  - a walk that ignores units can still meet a crowd. The P697f yield handles crowds.

### B. Rank by the straight distance from each slot's dock point
Step 1 of A, but no Dijkstra: order by the straight distance from the dock point to `_ore`.

- **Cost:** small (the dock-point core and the order key), with no new view method.
- **Risk:** it fixes a dock turned away from the ore, but not water, cliffs or buildings *between*
  the dock and the ore. Those were the expensive cases on Open Plains and Highlands, so B leaves
  part of the problem.

### C. Keep today's order and drop slots with a blocked dock
Use `_nearest_first`, but skip a slot whose raw dock tile is blocked (falling back to today's
order if every slot is).

- **Cost:** smallest.
- **Risk:**
  - it ignores facing and walls entirely;
  - since P697e a blocked dock works through the ring tile, so skipping it can push the
    refinery further away;
  - the gain is unclear and could even be negative.

## Recommendation
**Option A.**
- It is the only one that measures what the tankers pay.
- Its dock rule is the sim's own, through the shared pure core.
- The extra work is one bounded Dijkstra at event cadence.
- B is a fallback if A's size is too much for one PR: the dock-point core and the order key first,
  the walk second.

## Difficulty: Easy unchanged (needs Michael's yes)
Leaving Easy as today needs a per-level switch. Two ways:
- (i) a new boolean in `AiDifficultyDef`, for example `refinery_by_walk`: Easy false, Normal and
  Hard true;
- (ii) tie it to an existing level field.

(i) is clearer. A new data field is a design choice, not a number, but it changes how the levels
differ, so it **needs Michael's yes**, as does the choice of levels.

## Proof (Actions only)
- **Unit tests**, both seats:
  - a slot whose dock faces water ranks after an open-dock slot further away;
  - mirrored seats on a transpose map pick mirrored slots;
  - `Harvest.dock_point` equals the sim's dock on every dock-ring case;
  - the cache rebuilds after a new own building.
- **Goldens:** unchanged (the sim change is a refactor).
- **ai-maps** once on the head against main: pass counts, sides short of 2 refineries, harvested
  nothing. A per-side median dock-to-ore walk would show the effect directly, but needs a report
  column in `tests/ai/run_generated_ai.gd`; in scope or a separate PR is the lead's call.
- **Seat band** (balance, suite balance) and **mission bots** once.

## Not in P697g
- Moving an existing refinery.
- A separate aim for the second refinery (it shares `_ore`).
- The DockView follow-up from P697e (the arm and snap at a ring tile).
