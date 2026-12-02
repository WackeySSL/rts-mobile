---
name: project-separate-fields-decisions
description: ADR 0061 amendment 2026-12-01 (P824, branch claude/separate-fields-plan): one kind per field, nearest-seat rule, gap 6, yield 100, rows P824-P829, exception 36
metadata:
  type: project
---
# Separate fields (ADR 0061 amended 2026-12-01)

- Michael 2026-12-01: oil/gas and salt/lithium must not stand together. Block chequer superseded; a field is one kind.
- Rule (a), recommended: field kind = harvest kind of the anchored player with the least summed Manhattan distance (milli) over its cells; anchor = first spawned building row (footprint centre), else first row; ties to lower player but refused by data test/MapCheck; no anchor -> ore_mixed 0. Option (b) front pair (closest-sum mirror pair takes the farther seat) not proposed: heron/curlew forward fields sit inside the enemy base.
- Seats from spawns, not MapDef: a new MAP_ARRAYS field moves the map digest and every golden (mirror too). Still unhashed, no STATE_FORMAT bump (11); MapGen.VERSION 9 -> 10 only in P826.
- Gap `ore_kind_gap_tiles` 6 in rules.tres (RULE_SCALARS by the coverage test; tick never reads it). Fixed maps least 14 (dev showcase 7); 9 of 180 generated maps under 6.
- Yield: ore_mixed_percent 200 -> 100. 200 keeps the map total but doubles reachable income (stock moves from the enemy-side halves to home); 100 gives each seat exactly N x 20 = N/2 x 40 from every field nearer it.
- Measured: no self-mirrored field on any fixed map or 180 generated maps; tutorials are not seat-symmetric (one field per side); 6 generated fields where straight sum and ground distance disagree (P826 requires both).
- Rows: P824 docs, P825 sim (+look gate, exception 36), P826 generator, P827 AI (P814b fallback withdrawn, retry aim), P828 view/input/texts, P829 conditional salt ground; exit plan P821 withdrawn, P822 re-scoped. P823 was taken (jamb row), P830-P849 taken.
- Pitfall: FieldLayer already draws one prop per one-kind field (NO_CELL), so the look changes in the sim row; put the look gate on the row that changes the picture, not on a view row with no code.
- Pitfall: every RulesDef int must be a RULE_SCALAR (test_world_hash coverage), so even a map-only rule in rules.tres moves defs_hash; batch rule adds/removals into one row.
- Pitfall: a worktree needs `godot --headless --import` before a `--script` probe; a copied class cache from the main checkout can be stale and fail compiles.
