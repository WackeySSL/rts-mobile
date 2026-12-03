# P886 proof: shell hot streak and the fighters' tracer ("tank duel")

Look pending Michael's approval. Before is `origin/main` at 0cece1f04 (the outlined yellow
pill, the fighters' outlined tracer); after is the head of `claude/p886-streak-wt`.

## How these were made

`tools/capture/projectile_capture.tscn` (see its header), 2560x1440 (device scale 2) under xvfb
with the opengl3 driver, the `mid` shot (the shell several ticks into its flight) and the `launch`
shot (the tick after it left the barrel), at zoom 1.0 and 0.75. Portrait: the same tool at
1440x2560, case `tank`. This branch adds four cases to the tool, which `main` does not have, so
the "before" of those cases was captured from an export of `origin/main` with the same tool file
copied in:

- `aa`: `fossil_aa` (burst_stack_gun) shoots a `fossil_drone`.
- `fighter`, `fighter_renew`: a fighter shoots the other faction's fighter (a fighter's weapon
  targets air only). The weapon is hitscan, so the frame is the tick that holds the SHOT event,
  with the tracer fresh; the tool orders the attack itself, because a fighter does not pick a
  target on its own.

Sheets: `sheet_<case>.png`, rows `mid 1.0`, `mid 0.75`, `launch 1.0`, `launch 0.75`, columns
before | after, a 560x360 device px crop round the shot. Crops: `crop3x_<case>.png`, 220x140 device
px of `mid` at 1.0 and 0.75, enlarged 3x with nearest neighbour, before | after. Portrait:
`sheet_tank_portrait.png`, `crop3x_tank_portrait.png`.

## Honest read

- The streak is a white-yellow core with a soft orange glow behind it, a bright dash that points
  back along its flight. On the khaki grass and sand of Kestrel Flats it reads as a hot tracer:
  the core is white against the ground, the glow orange.
- It is far less visible than the pill. The pill was a 16x8 px yellow capsule with a dark outline;
  the streak is a few px wide. At zoom 1.0 a tank or heavy shell is easy to find on a still frame
  and short of obvious in motion; at zoom 0.75 it is a small bright dash, still findable, no longer
  striking. The artillery shell and the AA shells are smaller still: thin dashes.
- The orange is the glow, not the flame: the flame alone saturates to white-yellow at this size.
  On sand the glow adds little (additive light on a light ground), so there the white core carries
  it (69 luminance off sand, 128 off grass, `tests/view/test_shell_streak.gd`).
- Artillery: the streak follows the lifted, tilted shell and the ground shadow stays; its
  `mid` frame sits above the crop at zoom 1.0 (the shell is 70 px up), see the sheet.
- AA shells: thinner and hotter than the ground ones (white with a thin orange glow).
- Fighters: the new tracer is one pale-cream line, the old one an olive line with a dark outline
  pass; on this ground the new one is brighter and thinner. Rifles keep the outline (not captured:
  no rifle case; see the plan row's note in STYLE.md).

If the streak is too faint for Michael's taste, the knobs are data only: `shell_glow` (width,
alpha), `shell_core`, `shell_streak` (width, alpha, shortest and longest length) and
`shell_streak_ms` in `data/life_settings.tres`.
