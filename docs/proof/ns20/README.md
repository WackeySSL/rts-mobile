# NS20: the pause menu at the floor

Real screenshots of the pause menu (the battle scene, the real theme), taken by
`tools/capture/pause_capture.gd` on this branch. Floor of ADR 0066 at 2x: 640x360 dp sideways
(1280x720 px) and 360x640 dp upright (720x1280 px), no cutout. A consenting fake AdService: the
"Test ad" strip shows where it fits (upright). The Developer menu button (debug builds only) is
removed, so the shots show the release build. Compare with `docs/proof/ns5/14` to `17` (the
mockups Michael approved on 2026-12-07).

| File | Screen |
|---|---|
| `pause-1280x720.png` | Skirmish, sideways (no banner sideways, by policy) |
| `pause-720x1280.png` | Skirmish, upright, banner at the foot |
| `pause_mission-1280x720.png` | Mission c1m1 (five objectives), sideways |
| `pause_mission-720x1280.png` | Mission c1m1, upright, banner at the foot |
| `pause_mission_ticker-1280x720.png`, `pause_mission_ticker-720x1280.png` | Mission c1m1 2.6 s after opening: the long objective lines mid-run (Michael, 2026-12-08) |

The skirmish shots have Music switched off (`--music-off`): an on chip is the lighter plate with a
6 dp accent foot bar, an off chip the dark plate with a 2 dp grey bar (Michael, 2026-12-08). Since
2026-12-08 "PAUSED" has the top strip to itself and sideways Resume starts level with the card.

Debug build check (lead, 2026-12-08): `pause_dev-<profile>.png` show the menu with the Developer
menu at the four floor profiles (`smallest`, `smallest_cut`, `smallest_portrait`,
`smallest_cut_portrait`, 2x their dp), taken by `tools/capture/pause_dev.gd` (env `SHOT_PROFILE`).
No button word is cut (each word measured against its button's inner width; DEV MENU, SURRENDER and
VIBRATION fit exactly, the button takes its word's width). `test_pause_menu_look.gd` pins it.

`pause_dev_title_ticker-smallest_cut.png` (lead, 2026-12-08): the card's title is a TickerLabel, so
"KESTREL FLATS" at the cut sideways floor runs instead of ending in "…" (shot 2.6 s after opening,
mid-run; `--ticker`).
