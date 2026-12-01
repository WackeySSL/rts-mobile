# P764 round 2: the SKADET smoke darkened

Code: branch `claude/p764-life-rings` at a617472c6.

In round 1 the approved pale `smoke` strip almost disappeared over a SKADET building, and that
smoke is a damaged building's only cue. Round 2 keeps the same strip for the damage smoke (SKADET)
and the crater smoke, and darkens it by `damage_smoke_tint` in `data/life_settings.tres`, about
(0.55, 0.53, 0.50). Stack smoke and muzzle puffs stay pale. Soot, which marks KRITISK, is unchanged.
The smoke of damaged vehicles is darkened too, since it is the same damage smoke.

- `skadet-crop-before-r1-r2.png` (look at this first): a SKADET barracks at camera zoom 1, 1:1, at
  four ages. The columns are BEFORE (main, the drawn puffs), ROUND 1 (pale strip) and ROUND 2 (tint
  0.55).
- `skadet-tint-0.55-vs-0.40.png`: the same barracks with tint 0.55 and with a darker 0.40. Going
  darker moves it towards KRITISK's soot. Changing it is one value in `life_settings.tres`.
- `landscape-a_damaged_buildings-sheet.png` and `portrait-a_damaged_buildings-sheet.png`: scene
  (a) re-shot as BEFORE over ROUND 2.

The other four scenes are unchanged from round 1 (`../`).
