---
name: project-highland-decisions
description: ADR 0055 PROPOSED 2026-11-28 (P680, branch claude/p680-highland-plan): playable high ground, woods/houses/bridges, skirmish map generator; rows P680-P699, 16 questions
metadata:
  type: project
---
# Highland landscape + map generator (ADR 0055 proposed 2026-11-28)

- Michael 2026-11-28: no man-made rock; high ground playable now ("B ... ramps"); bridges, trees, abandoned houses; 13:35Z scope change: a generator, no fixed skirmish maps (fixed only for missions/tutorials/perf).
- Sim: World.height LOW 0 / RAMP 1 / HIGH 2 / CLIFF 3 (CLIFF = high cell with a low 8-neighbour, derived, cost 0 ground); cliff as a band of cells, not edges, so NO movement code or movement kernel changes; only FOG changes in both twins (high cells stamped only by ramp/high/air viewers, signature unchanged).
- MapDef.heights layer (`0`/`1`/`r`), MapDef.relief (view-only opt-in), MapDef.symmetry; ramps 2-4 wide x 1-2 long rectangles; no diagonal pinch; ramp_clearance_tiles 1 unbuildable; terrains bridge `=` and house `H` appended; scrub = woods (rule unchanged).
- Hashes: height in MAP_ARRAYS, STATE_FORMAT 8, exception 27 (P681, every golden); exception 28 (P692 perf_bases relief). Next free 29. Replay.FORMAT 4 holds the map spec.
- View: lifted rigs sort at ground y + lift + SORT_PAD 8 (40 px on a plateau); their shadow and ring move into the sorted world (ring art on PAGE_SORTED); no silhouettes for lifted rigs; ground_at gives exact points on tops/ramps; placement uses it (supersedes A8's flat inverse); relief band <= 640 rows (supersedes A5's 224); <= 2,400 relief sprites per 64x64.
- Generator in game/sim/mapgen (pure, main thread before from_scenario), DetRng.create(map_seed, STREAM_MAPGEN 2), MapGen.VERSION covers code + preset data, other versions refused; map seed separate from match seed; catalog ids kestrel_flats/map_2/map_3 become landscape types so trophies/unlocks/wins keep keys.
- Recommended transpose symmetry (screen left-right mirror; starts on the anti-diagonal so AiMemory's point mirror still holds); AI spiral needs a reflected frame (P684); half turn shows one seat the back of all cliffs.
- In-flight: #733 + d4b merge; d3 merges with 4f9c3189 (walls on in main.tscn) reverted; walls on in P691 with per-map opt-in.
- Pitfall: HOW_TO_PLAY "Not yet in the game" rows use `later-` ids and ids never change, so don't draft rows there early; land them in the PR where players first see the feature (P698).
- Pitfall: a mid-task scope change from the lead (generator) replaced the map-redesign rows; fold it into the same row range instead of a second plan.
- ACCEPTED 2026-11-28 ("Ja til alle", all A). Amendment 2026-11-29 (P680b, branch claude/p680b-ramp-shapes): ramp_width_max 4 -> 8; corner ramp = an L component (box minus one notch of authored HIGH), depth exactly 2 (new ramp_corner_depth_min 2 to ramp_length_max 2), arms 3-8, CORNER_NW 4 / NE 5 / SE 6 / SW 7 = screen n / e / s / w; no concave corners; RAMP_STRIDE 7 (shape replaces filled, then depth); no golden.
- Corner lift is a rounded cone (integer isqrt), not mitred min(u, v), which reads man-made. No fold: d(screen y)/dU 0.016 > 0.0113 at D = 2000; D = 1000 folds.
- Corner kit is 12 pieces (n, e, w x outer, inner, 2 sides), s left out (question R2); P686 packs the relief band tallest-first (kit order + 140 = about 700 > 640). The generator ramp mix is preset data (10 fields), class 0 (ne/nw, corner n) before class 1; the AI reads ramps as mouths (1 straight, 3 corner). Rows P681b, P685b, P686b (P686 split taken), P688c; P681b gates P693b and P683.
- Pitfall: grid N = screen ne, W = nw, E = se, S = sw; the lift never moves screen x, so taps solve on constant-screen-x lines and a monotone check there gives the fold condition.
- Pitfall: agent memory is tracked in git. Edit the worktree copy and commit it on the branch, and grep the worktree (not the shared checkout, which can be stale) before you write a new memory file.
- P694c plan (2026-11-29, branch claude/p694c-outlines-plan): outline rules O1-O6 in `data/mapgen/outline.tres` (MapOutlineDef: run 5, stair 6, square 100 per mille, 1 per 12-cell blob, turns >= 300 per mille, 37 exact patterns = base/4 inner/16 side/16 outer of 256); pass after ramps, frames kept, no new draw (reads the noise field), never disconnects low ground; misses never refuse a map; VERSION 5; P694d reshapes the tutorials (exception 30); Kestrel/Heron/Curlew frozen (O-Q1); questions O-Q1..O-Q4.
- Pitfall: `MapGen.generate` returns no map on a budget-out (`if result.ok or budget.exceeded: return result`) although ADR 0055's P694 note promises the fallback; Highlands 64 seed 6 runs out today (2,999,032 visits). Measure cost claims headless (`godot --headless --script` with the main checkout's class cache copied into the worktree's `.godot/`) instead of trusting a row's quoted worst case.
- Pitfall: the blend kinds (ore, woods, sand) only have side + corner pieces, so only rectangles more than 1 apart are exact for them; "no rectangles" and "0 blend fallbacks" conflict unless the art or the count changes.
