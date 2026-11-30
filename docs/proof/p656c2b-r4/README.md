# P656c2b round 4: Curlew Crags, round 3 and round 4 (Michael's pick (b), 2026-11-30)

Real game, 2560 x 1440, fog hidden, walls off (as in the game), `scenes/dev/roads_capture.tscn`.
Round 4 is claude/p656c2b-r2's draft head.

- `crags-<r3|r4>-<pass|fort|mesa>-zoom-1.0.png`: the same three views as before.
- `crags-<r3|r4>-rock-band-zoom-2.5.png`: the long rock band at (20, 27), close up.

Round 4: the rocks are scattered across the rock ground instead of one a cell. `RockScatter` places
outcrops from a fixed hash and a low-frequency noise, anywhere in a cell (on borders too), more in
some stretches and none in others; a rock is kept only when it and 0.2 tile around it lie on rock,
so none touches ground a unit may cross, and the other half gets its mirror image. 6 outcrop shapes;
136 rocks on Curlew Crags. Everything else is round 2 and 3: no stones on the turf, a plain pass
floor, no strata.

Trade-off: a rock line one cell wide (the walls round the ore fields) has no room for a rock with
its clearance, so it shows plain grey rock and its ragged edge only.

Units: the capture rig places four tanks by hand at fixed cells (`World.add_unit`, no pathing), so the
heavy tank at (16, 26) stands on the rock band. In play it could not: rock is blocked ground in every
terrain set (`data/terrain/standard.tres`, rock cost 0 for foot, wheeled and tracked).
