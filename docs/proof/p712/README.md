# P712 look page: the mission result

Proof only (not for main). Branch `claude/p712-mission-result`. The battle scene on the P701 test
rig (`tests/sim/mission/mission_rig.gd`) after 30 ticks, ended by a surrender, at the sizes of ADR
0015 §6 with their UI profiles. The flow, the award and the XP are fakes:
- **VICTORY:** a realistic end. Both primaries are DONE, the keep-alive objective was held (DONE),
  and the bonus was MISSED part way ("Points 1 of 2"). It earns 2 of 3 stars, the second for the
  first time on this try (NEW), with 2 captives rescued and a next mission. The rig has a single
  bonus objective, so there is no shot with one bonus done and one missed.
- **DEFEAT:** the primary was MISSED, the squad lost (FAILED) and the bonus MISSED. A loss pays
  nothing, so there are no stars and no NEXT MISSION.
- **Rank:** the XP box shows the real rank title from data ("RANK 3  LANCER"). The doubled
  "RANK3" in the first shots was the test fake's title.

An objective still open at the end reads **MISSED** with its progress. A keep-alive objective
(FAIL role) that never failed was held, so it reads DONE with the check.

The objective words are **stand-ins** registered only for these shots (P713 writes the real ones).
The rig's objectives stand as the match left them: the hidden one ("Hold the yard") has no line.
The XP box and the banner rule are the skirmish's.

| Size | VICTORY (NEW star) | DEFEAT |
|---|---|---|
| 1280x720 | ![](p712_1280x720_victory.png) | ![](p712_1280x720_defeat.png) |
| 2400x1080 | ![](p712_2400x1080_victory.png) | |
| 2048x1536 | ![](p712_2048x1536_victory.png) | |
| 720x1280 | ![](p712_720x1280_victory.png) | |
| 1080x2400 | ![](p712_1080x2400_victory.png) | ![](p712_1080x2400_defeat.png) |
| 1536x2048 | ![](p712_1536x2048_victory.png) | |

What to check:
- Each objective line carries its glyph and its word (DONE, FAILED, BONUS, MISSED), never colour alone.
- The stars are lit or dim, and "2/3" says the count in words, so colour is never the only cue.
- NEW stands under each star earned for the first time.
- NEXT MISSION has its own full-width row upright; sideways it shares the row with RETRY and
  MISSIONS, because the height is short. Every button is at least 48 dp.
- The panel fits inside the safe area at all six sizes with no scrolling (tested on each phone's
  own dp, after a win and after a loss).
- Skirmish and lessons keep the units table, PLAY AGAIN and BACK.

## New strings (for Michael's copy check)

| Key | Words | Where |
|---|---|---|
| `RESULT_NEXT_MISSION` | NEXT MISSION | starts the chapter's next mission (after a win, when there is one) |
| `RESULT_RETRY` | RETRY | plays the same mission again from the start (a mission's PLAY AGAIN) |
| `RESULT_MISSIONS` | MISSIONS | back to the Missions screen (a mission's BACK) |
| `RESULT_NEW` | NEW | under a star earned for the first time |
| `RESULT_STAR_COUNT` | 2/3 (`%d/%d`) | the stars earned of three, beside the stars |
| `RESULT_RESCUED` | Rescued 2 (`Rescued %d`) | when captives were rescued |
| `RESULT_DELIVERED` | Delivered 1 (`Delivered %d`) | when objects were delivered |
| `RESULT_MISSED` | MISSED | an objective still open when the mission ended |
| HOW_TO_PLAY `later-missions-result` | Finish a mission: Not shown yet (missions come with their first chapter): the result says VICTORY or DEFEAT and lists the mission's objectives, each with its mark and its word (DONE, FAILED, BONUS, or MISSED for one you did not reach in time). After a win it shows three stars and how many you have, such as 2/3: one for the win, one when every bonus objective is done and one for a fast win; a star you earn for the first time says NEW. It also says how many people you rescued and how many objects you delivered, when there were any. NEXT MISSION starts the next mission of the chapter (after a win, when there is one), RETRY plays the same mission again from the start, and MISSIONS goes back to the list | docs/HOW_TO_PLAY.md |

The objective lines reuse the card's words, which Michael approved on 2026-12-01.
