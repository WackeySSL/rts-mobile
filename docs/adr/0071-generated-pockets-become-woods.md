# ADR 0071: Generated pockets become woods, not rock

**In short, for Michael:** on a skirmish map, the flat grey rock is gone. Ground that no army can
drive to is now woods. Where a way leads in on foot, infantry can walk into those woods. A hollow
that cliffs or water close off on every side becomes woods too. Nobody can walk into it, but a
transport can set a squad down there. The trees are the ones every other wood uses, unless you
choose a denser, darker look after you see the shot. Rock stays on the hand-made maps (the
tutorials, the fixed maps and the test maps); that is a later row.

Status: **proposed, 2026-12-17** (row 256, WOOD0, branch `claude/rock-to-woods-plan`, base `main`
at f8b379d86). Michael picked the direction on 2026-12-17: "Tag R2 som skov" ("Take R2 as forest").
The questions he still has to answer are in section 9 of the plan,
`docs/plans/2026-12-17-rock-to-woods.md`.

**Note, Michael 2026-12-17: "Ja til alle 3"** (plan section 9, questions 2-4, as recommended):
closed hollows that no unit can walk into become woods too; a transport may set a squad down in
such a hollow; rock on the tutorials and the fixed maps is a later row, tutorials first. Question 1
(plain or denser woods) waited on WOOD2's shot.

**Note, Michael 2026-12-17, after the pr-1290 preview: "det ser fint ud"** (question 1): plain
woods, the same trees as every other wood. WOOD4 (denser woods) is dropped.

**Supersedes, once accepted** (each gets a dated note; no accepted line is rewritten):
- **ADR 0055 §12, "Validation before use"** (line 385: "becomes the blocked terrain around it") and
  **"Pockets"** (lines 452-454: "becomes rock"). A pocket now becomes woods.
- **ADR 0055, "Rock pockets (follow-up b, 2026-11-29)"** (lines 1631-1666): rock growth and the
  rock-to-water repair are retired (§4).

## Context

- `MapCheck` fills every pocket, for the FOOT class and the TRACKED class
  (`game/sim/mapgen/MapCheck.gd:15`, `:71-109`). A pocket is a walkable cell that start 0 cannot
  reach. `MapPockets._put` (`game/sim/mapgen/MapPockets.gd:164-230`) tries these in order: plateau,
  then woods (only for a tracked pocket that touches woods, `:215-218`), then water, then rock
  (`:221-230`). When a pocket is too big to raise whole, its inside becomes rock (`:208-214`). A tree
  or house that the rock shuts in becomes rock as well (`_absorb`, `:300-329`).
- `MapOutline` then grows rock into blobs that fit the 37 patterns (`_grow`,
  `game/sim/mapgen/MapOutline.gd:273-415`). It also turns rock beside water into water
  (`repair_pockets`, `:165-264`). Both exist only because the wall kit draws rock with
  37-pattern pieces. Woods are props and need no pattern.
- I measured this headless on 30 maps: the 3 types at size 56 with seeds 1-6, and at size 64 with
  seeds 1-4. A throwaway copy of the code counted rock by its source.
  - 20 of the 30 maps have rock, up to 581 cells on one map.
  - About 95 % of the rock fills FOOT pockets: ground that no unit reaches on the ground, mostly
    hollows ringed by cliffs. Most of the rest is one tracked-only pocket of 255 cells on
    kestrel_flats 64, seed 3.
  - Rock growth added 0 cells on all 30 maps.
  - Michael's spot (kestrel_flats seed 12345, size 56, around (30, 38)) is a FOOT pocket: a low
    hollow that the plateau's cliffs close off.
- Woods are `scrub`, with cost 10/0/0 (`data/terrain/standard.tres:20-24`). Wheeled and tracked
  costs are equal on every terrain (`tests/sim/mapgen/test_mapgen_rock_growth.gd:331`). So for
  every vehicle, woods and rock are the same ground. Only infantry tells them apart.

## Decision

1. **Woods where rock was.** Wherever the generator writes rock today, it writes woods (`^`): in
   `_put`'s last resort and inside a raise that covers only the rim. A crossing still goes back to
   water (`MapPockets.gd:224-226`). `_absorb` is no longer called, because woods may hold a house.
   The order of plateau, woods and water does not change.
2. **A wood that nobody reaches is settled.** In `MapPockets.fill`, a FOOT pocket whose low cells
   are all woods is skipped. Without this, `_fill_pockets` would fill the same pocket again in every
   round until the budget ran out. Filling woods changes no reach: those cells were unreachable on
   foot, so they were unreachable for vehicles too.
3. **No new terrain id.** The cells are plain `scrub`, drawn by `PropKit` with 1 to 3 trees per cell
   and no view change. A `thicket` id would grow the terrain set. Every fixed-map golden would then
   move, as at P681 under exception 27 (`data/dev/perf_gate.tres:53-54`). It would also need new
   kit pieces in the view, and buy nothing a view rule cannot. A denser look, if Michael asks for
   it, is a view rule only (plan row WOOD4).
4. **Rock growth and the rock-to-water repair are retired** in a second sim row (WOOD3), once no
   generated map makes rock. That row moves no map. Its proof is that the 90-map digest table keeps
   the same values under the new version.
5. **Hand-made maps keep their rock.** They have no generator pass. Their look is a later row.
6. **Versions and pins.** `MapGen.VERSION` goes 14 -> 15 (WOOD1) and 15 -> 16 (WOOD3). Only the
   generator digest and the generated-map pins move. Under the P826 precedent
   (`docs/plans/2026-12-01-separate-fields.md:170-171`), that needs no named exception. The next
   free exception number is 38 (ADR 0070 took 37). It is used only if a fixed-map state golden
   moves, which would be a bug.

## Consequences

- No grey rock on generated maps. Woods rise from about 50 cells a map to up to about 600, at 1 to
  3 tree sprites each. ADR 0055 allows at most 2,400 relief sprites on a 64 x 64 map (line 275).
  WOOD2 counts the sprites; I found no test that enforces this budget.
- Infantry gains ground only in tracked-only pockets, which are rare. A transport can now set a
  squad down in a wooded hollow, which rock refused (`game/sim/Carry.gd:16`). The same is already
  possible on a cut-off plateau. The AI never unloads (no `UNLOAD` in `game/ai/`).
- The ring-1 rule counts rock as raised and woods as not (`game/sim/MapRelief.gd:576-582`). Fewer
  attempts are refused, so many seeds give different maps. Every VERSION 14 map code, replay and
  resume file is refused, as at any bump (`game/sim/mapgen/MapGen.gd:12`).
- The AI reads costs per class (`game/sim/KnownGround.gd:40`, `ReliefFacts` tracked ground). For
  harvesters, dock lanes, search and placement, woods equal rock. Placement refuses woods
  (`game/sim/Placement.gd:88-94`).
- The crest shadow over low rock that #1286 lacks now shows only on `perf_bases` and
  `walls_sandbox`.
