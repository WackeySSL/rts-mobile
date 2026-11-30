# P656c2b round 3: Curlew Crags, round 2 and round 3 (Michael's pick (a), 2026-11-30)

Real game, 2560 x 1440, fog hidden, walls off (as in the game), captured with
`scenes/dev/roads_capture.tscn`. Round 3 is claude/p656c2b-r2's draft head.

- `crags-<r2|r3>-pass-zoom-1.0.png`: the west pass at (10, 27).
- `crags-<r2|r3>-fort-zoom-1.0.png`: the walled ore field at (28, 20).
- `crags-<r2|r3>-mesa-zoom-1.0.png`: the north-east mesa at (42, 7).
- `crags-r3-rock-band-zoom-2.5.png`: a close-up of the long rock band at (20, 27).

Round 3: each rock cell carries one larger, irregular outcrop (two of the four bases) or two smaller
ones (the other two), tight heaps of faceted grey rock stretched along a random axis, in place of
the small boulder clusters; the kit picks a cell's base by its hash. Everything else is round 2: no
stones on the open turf, a plain pass floor, no straight strata.

Limit: each rock cell is its own piece, so every cell has its outcrop near its middle and a long
band keeps a faint rhythm of one rock a cell; the hash breaks the layout, not the spacing.

Units: the capture rig places four tanks by hand at fixed cells (`World.add_unit`, no pathing), so the
heavy tank at (16, 26) stands on the rock band. In play it could not: rock is blocked ground in every
terrain set (`data/terrain/standard.tres`, rock cost 0 for foot, wheeled and tracked).
