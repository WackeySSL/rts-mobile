# Design note: a separate aim for the AI's second refinery (P697h)

Date: 2026-12-04. Author: gameplay lane (s12), row P697h, on branch `claude/p697h-design` (base
`main` at a4611d41f). A design note only: no code. It builds on P697g (the refinery site by the
tankers' walk, `docs/plans/2026-12-04-p697g-refinery-walk.md`, branch
`claude/p697g-refinery-walk`), which is waiting for Michael's answer. Every new number is marked
**needs Michael's yes**.

## Problem
`AiEconomy._orient` sets one aim, `_ore`: the explored own-kind ore cell nearest the
Headquarters (by the relief walk on relief maps), kept once set. Every refinery the AI places
ranks its slots toward that one cell. Since P697g the ranking is the tankers' walk from `_ore` to
each slot's dock point, but the aim is still shared. So the second refinery ranks slots by the
walk to ore the first refinery already serves. The slots near that ore are taken by the first
refinery and the base, so the second one lands far out on the spiral.

The at-placement probe (single seeds, P697g's tree, old ranking against new by swapping the one
call). For every refinery a side placed before tick 7500: the walk from its dock point to the
side's aim cell at that moment, over the ground the side knows, in tenths of a tile, P1/P2:

| Map | Seed | 1st refinery | 2nd refinery | 3rd |
|---|---|---|---|---|
| Open Plains | 1 | 52/52 → 52/52 | 118/118 → 118/118 | – |
| Open Plains | 2 | 110/110 → same | – | – |
| Open Plains | 3 | 82/82 → same | – | – |
| River Valley | 1 | 84/84 → same | 198/178 → same | – |
| River Valley | 2 | 40/40 → same | 114/176 → same | – |
| River Valley | 3 | 78/78 → same | **unreachable** both → same | – |
| Highlands | 1 | 40/40 → same | 92/92 → same | – |
| Highlands | 2 | 80/88 → same | **228/236 → 136/144** | – |
| Highlands | 3 | 58/58 → same | 352/386 → same | – |
| Curlew | 2, 5, 8 | 44/44 → same | 106/106 → same | 106 → 92 (one side, seed 2) |
| Heron | 1, 4, 7 | **50/50 → 24/24** | 72/72 → same (placed ~500 ticks earlier) | – |

- On generated maps P697g leaves the first refinery as it was on all 9 seeds (the first slot near
  the ore already had the best dock), and moves the second only once.
- The long tail is the second refinery: 19.8, 22.8, 35.2 and 38.6 tiles, and one with no walk
  at all (River Valley seed 3). That is where a gain on generated maps lies.
- P697g-0's report column measures the same tail at tick 7500 (sides walking 14–15 tiles on Open
  Plains and River Valley, one Highlands side 46.8 tiles).

## What stays
- The first refinery: aim `_ore` and P697g's walk, unchanged.
- The placement check, the resume index, the tries budget and the dense fallback.
- The AI reads the World only through `PlayerView` (ADR 0020 §1) and knows only ore it has
  explored (GDD pillar 4).
- Seat symmetry: mirrored seats must pick mirrored aims. Every key below is mirror-invariant and
  ties go to the cell's place in the base's own frame (`_turns`, `_reflect`), as `_nearest_ore`
  does today.
- No new sim state, no new Command, no tick cost: all of it runs at the refinery's PLACE, at
  event cadence.

## Proposal: the nearest unserved own-kind field
1. **Fields.** Group the known ore cells into fields: 8-connected groups of explored own-kind ore
   cells, as `WorldLoad.ore_fields` groups the map's cells. Computed from the view's `ore_cells`,
   `ore_kind` and explored cells only, so a field the side has seen half of counts as the half it
   knows. (A pure static over a cell list, so the AI and `WorldLoad` can share one grouping core;
   the sim keeps its result.)
2. **Served fields.** A field is served when an own refinery (complete or a site) stands near it:
   the walk from the refinery's dock point (`Harvest.dock_point`, P697g) to the field's nearest
   cell is at most **`serve_walk`** (a new number, **needs Michael's yes**; a first guess to
   probe: 80, i.e. 8 tiles, about the authored maps' first-refinery walk). The walk is P697g's
   `KnownGround` walk, from the field's cells.
3. **The aim.** When the head is a refinery and at least one own refinery already exists (a site
   counts), the aim is the known own-kind ore cell of an unserved field that is nearest an own
   dock by the same walk as step 2 (the least over the own docks). Ties go to the base's own
   frame. "Nearest" is the docks' walk, not the Headquarters': the HQ's footprint blocks a walk
   from its own cell, and the walk from the docks is what the tankers pay (the lead agreed,
   2026-12-04; the P697g+h probe measures it this way).
4. **The ranking.** The slots are ranked by P697g's walk from that aim (`_walk_first`), with the
   same key (reachable first, walk, straight distance, slot). P697g's `_ore_order` cache is
   already keyed on the aim, so a new aim ranks the slots again.
5. **Too far.** A field whose nearest cell is further than **`second_field_max`** from every own
   dock by that walk (probe value 300, i.e. 30 tiles) (a new number, **needs Michael's yes**) is not an aim: a refinery far from the
   base is hard to defend and its build slots run out (the spiral has a fixed size). Without
   this cap the AI could send a site toward the map's middle.

### When no unserved field is known
The aim falls back to `_ore`, the first refinery's aim: exactly P697g's behaviour today. So a
side that has explored only its home field places as it does now, and P697h can only change a
placement where it knows a second field. The fallback is taken again at each PLACE, so a field
scouted later is used by the next refinery search (the cache rebuilds on the new aim).

A small field may not be worth a refinery. A minimum size (cells known) would be a third new
number; this note leaves it out and lets the probe show whether one-cell fields are picked. If
they are, it comes back as a question with numbers.

## What it does not fix
- **River Valley seed 3** (no walk to any dock). The walk from `_ore` reaches no slot of the
  spiral there; a new aim helps only if the unserved field lies on the base's side of the water.
  The probe will tell; it is not promised.
- **Ore running out.** The view has no ore amounts (fog: the side cannot know what the other
  side took), so "served" and "unserved" are about place, not ore left. A field emptied by the
  enemy can still be an aim. Out of scope.
- **Tanker assignment.** Tankers still go where `Harvest` sends them. A second refinery on a
  second field only helps if its tankers load there; the code row checks how `Harvest` picks a
  tanker's ore and says so in its PR, without changing the sim.
- **More than two refineries.** `refineries_max` is 2 on every level today; the rule is written
  for "any refinery after the first", so a third would take the next unserved field.

## Cost and risk
- Production code: about 80–150 lines in `game/ai/AiEconomy.gd` (fields, served test, the aim),
  plus the shared grouping core. One walk per own refinery (at most `refineries_max`, 2 today)
  serves both the served test and the aim.
- Authored maps: where a side knows a second own field within the cap, its second refinery
  moves, so authored AI play (Curlew, Heron, Kestrel) may move. Goldens of AI play (the capture demos,
  the scout tick) are expected to move and are re-pinned with a note, as in P697g.
- No sim change: no state hash, no kernel, no STATE_FORMAT change.

## Proof (Actions only, after Michael's yes on the numbers)
- **Unit tests**, both seats:
  - fields group as `WorldLoad.ore_fields` on the same cells;
  - a field within `serve_walk` of an own dock is served, one beyond is not;
  - with an unserved field known, the second refinery's aim is its nearest cell; with none, the aim
    is `_ore`;
  - a field beyond `second_field_max` is never the aim;
  - mirrored seats on a transpose map pick mirrored aims.
- **The at-placement probe** above, re-run on the head (the same seeds): the second-refinery
  column is the acceptance measure.
- **ai-maps** once on the head against P697g's head: the "Dock walk" column (P697g-0), pass counts,
  sides short of 2 refineries.
- **Seat band** (balance, suite balance) and **maps** (suite maps), and **mission bots**, once
  each.

## Order
P697h needs P697g merged (it reuses `_walk_first`, `KnownGround` and `Harvest.dock_point`). The
two numbers above need Michael's yes before the code row starts.
