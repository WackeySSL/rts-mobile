# Row 274: what is left to save (s17, 2026-12-24, parked by Michael's "Det må være godt nok")

Row 274, the list for EVERY tick frame. Read and counted, nothing built.

First catch_up: expected, but it is part 7, not 8 or 9. The rigs the stagger skips do their looks there again on row frames.

IN SHORT: with the same picture I expect bases at about 5.3, not safely 5.2. With sounds started one frame later (nothing to see) 5.2 becomes realistic. With dust and smoke one frame later as well, likely.

Basis. Counts are from a replay of bases' heavy window (ticks 1 to 186), per tick frame. The ms are my estimates: the card's figure for the layer, shared out over its counted work. Treat them as uncertain by a factor of two. All raw; 1 % of work_tick is about 0.15 ms.

What part 8 cannot reach: in the heavy window 73 of 147 rigs move and 36 have a target (17 do both), so only 49 are calm. My 62 % was over the whole 900 ticks, which is the wrong window for the p95; sorry.

SAME PICTURE
A. UnitLayer.update (4.76), about 98 rigs take the full pass, about 45 us each. Per tick frame it makes 155 projections, 78 lift reads, 98 stagger calls, 46 looks, and three nested calls for each of 51 squads.
 - Write the projection, the stagger answer and the squad's tick step into the loop instead of calling them; look only when a unit enters a new cell; no lift read while a unit stays on low flat ground.
 - Estimate 0.3 to 0.6 ms. Risk: low to medium (same arithmetic, the byte tests catch a slip). About 80 lines; UnitLayer.gd is at its line limit, so some must move out first.
B. HealthBarLayer.plan (1.23): walks 175 rows for 79 bars, 42 of them made anew, with 84 projections and 42 lifts that UnitLayer has just worked out.
 - Take the ground point from the rig; walk only rows that can have a bar.
 - Estimate 0.2 to 0.4 ms. Risk: medium (which rows can have a bar: selected, hit, damaged building). About 60 lines.
C. ProjectileLayer (1.06), only about 8 projectiles a frame. In every frame with a live projectile it reads all its settings tables again (10 weapons, 3 kinds, by my count about 150 look-ups by name), though they do not change in a match.
 - Read them once a match, as AirFx does since part 1.
 - Estimate 0.2 to 0.4 ms. Risk: low. About 40 lines. The best value of the three, also on the frames without a tick.
Together 0.7 to 1.4 ms of 15.2, that is 5 to 9 %: 5.59 becomes about 5.1 to 5.3.

ONE FRAME LATER (1/60 s), for Michael
D. BattleSounds' handler (0.55): start the sounds in the next frame. Nothing to see; 17 ms later in sound. Estimate 0.4 to 0.5 ms. About 20 lines.
E. GroundFx (0.33) and AirFx's births: dust, exhaust and smoke puffs are born one frame later. Estimate 0.3 to 0.8 ms; uncertain, because AirFx's 1.97 is mostly the row merge, which has to stay. Shots, hits and explosions (EffectsLayer) would NOT move. About 60 lines; risk medium (a new tick may come before the late frame, then it has to run first).
I would not touch the fog or the number of puffs.

My order: C, then D if Michael agrees, then B, then A. Cards after C and D may already show that A is not needed.
