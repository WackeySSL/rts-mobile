# NS5: menu mockups for the look gate

Godot screenshots (not Figma) of the screens proposed in `docs/plans/2026-12-07-no-scroll-menus.md`,
with Michael's answers of 2026-12-07 (CONTINUE / PLAY / MORE, paged text, Settings tabs, Skirmish
steppers, pause row [Restart | Surrender | Exit], the licence text as the one scroll). They are stubs
built with the real `theme.tres`, `MenuScreen`'s frame, header and footer, the real fonts, tokens
and the menu backdrop, with real words from `data/` and the translation tables. No feature behind them.

Size: 640x360 dp sideways and 360x640 dp upright, at 2x (1280x720 and 720x1280 px), from the
`UiScale` override of an Android 1920x1080 phone at 480 dpi. No cutout (the frame is the safe rect).
The banner is the fake "Test ad" strip with 16 dp of air (the plan's start page), 50 dp tall.

Regenerate (tool: `tools/capture/menu_mockups.gd`, not exported):

```
xvfb-run -a -s "-screen 0 1280x720x24" godot --rendering-driver opengl3 --resolution 1280x720 --path . res://tools/capture/menu_mockups.tscn -- --out=docs/proof/ns5
xvfb-run -a -s "-screen 0 720x1280x24" godot --rendering-driver opengl3 --resolution 720x1280 --path . res://tools/capture/menu_mockups.tscn -- --out=docs/proof/ns5
godot --rendering-driver opengl3 --path . res://tools/capture/menu_mockups.tscn -- --sheet=docs/proof/ns5
```

`contact-sheet.png` holds all of them, labelled (landscape left, portrait right).

| # | Screen | Files (landscape / portrait) | Banner |
|---|---|---|---|
| 01 | Main menu | `01-main-*` | not shown |
| 02 | Main menu | `02-main-banner-*` | shown, 16 dp air |
| 03 | PLAY level | `03-play-*` | none by plan |
| 04 | MORE level | `04-more-*` | none by plan |
| 05 | Skirmish | `05-skirmish-*` | none |
| 06 | Settings, SOUND tab | `06-settings-*` | none |
| 07 | Missions | `07-missions-*` | none |
| 08 | Briefing, MAP & GOALS | `08-briefing_goals-*` | none |
| 09 | Briefing, BRIEFING | `09-briefing_text-*` | none |
| 10 | Rank, RANK tab | `10-rank-*` | none |
| 11 | How to play, Camera page 1 | `11-how_to_play-*` | none |
| 12 | Licences list, page 1 | `12-licences-*` | none |
| 13 | Licence text (the one scroll) | `13-licence_text-*` | none |
| 14 / 15 | Pause menu | `14-pause-landscape`, `15-pause-banner-portrait` | none sideways, shown upright |
| 16 / 17 | Pause menu in a mission | `16-pause_mission-landscape`, `17-pause_mission-portrait` | not shown |
| 18 | Result, mission won (rank-up, offer, NEXT MISSION) | `18-result-*` | none |

## Where the plan's budget does not hold (shown anyway)

- Mission rows: the theme's `MenuMapCard` has 12 dp margins, so a 56 dp row needs a compact card
  (no margins on the card, 6 dp inside). Shown that way; NS14 needs the variation.
- Pause rows: [Restart | Surrender | Exit] and the chips do not fit three across at the theme's 15 sp
  (buttons) and 18 sp (chips) in 336 dp or in the sideways right pane (292 dp). Shown at 12 sp, and the
  sideways card at 264 dp instead of 300. "Leave mission" shows as LEAVE.
- Tabs: four Settings tabs and three Rank tabs do not fit upright at 18 sp; shown at a smaller
  measured size (the plan's icon fallback is not drawn).
- START in the footer is 48 dp here. Today's briefing START is 64 dp; at 64 dp Briefing MAP & GOALS
  sideways would be about 16 dp over its room.
- Briefing MAP & GOALS sideways has 4 dp to spare with a 216 dp map; Missions 3 dp; Licences list 5 dp.
- The theme has no scroll bar style: the licence bar (10 dp, amber) is styled in the tool.
