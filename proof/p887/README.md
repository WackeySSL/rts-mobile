# P887: the falling bomb, a bomber run before and after (round 2)

Stills from the battle scene (1280 x 720 window), Kestrel Flats: an Ironward Drillhead bomber
ordered onto a Facet scout; the shots follow its second bomb, which kills the 220 hp scout. Each
crop is 240 x 170 px around the target, at twice the size (nearest neighbour). Left: before (main:
the bomber's shot is a tracer line, and the target's burst goes off at the release). Right: after
(branch `claude/p887-bomb-body`): the baked bomb of P881 falls from under the bomber over 450 ms,
dropping as 1 - t^1.5, and the target's burst starts at the landing.

| File | What it shows |
|---|---|
| `p887_bomber_run_sheet.png` | all six rows: 67, 267 and 467 ms after the release, at zoom 1 and 0.75 |
| `p887_zoom1_overview.png` | the three zoom 1 rows only |
| `p887_t1_*.png`, `p887_t4_*.png`, `p887_t7_*.png` | each row alone (67 ms, 267 ms mid-fall, 467 ms just after the landing) |

Known limit: the bomb is hitscan in the sim, so the target's health drops, and a kill takes the unit
away, at the release (the scout is gone in every right-hand frame). The view does not fake that:
only the target's own effects (the burst or fade of a kill, the hit flash and chips on a building)
wait for the landing. A real sim projectile would change balance and is a separate row.

Proof only, not for merge. The shot script is not committed.
