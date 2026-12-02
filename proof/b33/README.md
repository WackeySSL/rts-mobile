# B33: before and after, buildings on high ground

Stills at zoom 1 (1280 x 720 window), each crop 360 x 240 px around the building shown at twice
the size (nearest neighbour). Left: before the fix (`main`'s WallLayer). Right: after it (branch
`claude/b33-high-ground-plate`). The Treadline is P716's map (branch
`claude/p716-black-box-treadline`, the same WallLayer as main); Ridge Watch is on main. The fog was
lifted by the map reveal so the plateau shows; nothing else differs between the two shots.

| File | Building | What changes |
|---|---|---|
| `b33_grid_hub.png` | Grid Hub (3x3) and the Crew Hall (2x2), The Treadline | the whole base plate and the cast shadows come back |
| `b33_salt_hall.png` | Salt Hall (3x3), The Treadline | the notch along the front of the plate is gone; the shadows show |
| `b33_rail_battery.png` | Rail Battery (1x1), Ridge Watch | the plate was whole; its cast shadow (and the squad's) was under the ground and now shows |

Cause: an interior high cell's ground sorted at its own cell centre, but a building sorts at its
footprint centre plus a 16 px pad, so the ground of its front cells (and of the cells its shadow
falls on) drew over it. The fix sorts that ground 24 px earlier (`WallLayer.GROUND_SINK_PX`).

Proof only, not for merge.
