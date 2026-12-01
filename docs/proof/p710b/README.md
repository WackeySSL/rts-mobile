# P710b look page: the mission's pause menu, its Leave and the convoy's line

Proof only (not for main). Head `claude/p710b-mission-pause` (see the PR). Shots taken before P710a's review fixes, which do not change the pause menu; the card now also hides while the menu is open. The battle scene on the
P701 test rig (`tests/sim/mission/mission_rig.gd`) after 40 ticks, at the six sizes of ADR 0015 §6
with their UI profiles, the fake ad service in place of AdMob ("Test ad").

The objective words here are **stand-ins** registered only for these shots ("Destroy the power
plant" and so on): the rig's keys have no words, and P713 writes the real ones. The mission's
title line is empty because no mission is in the catalog yet (`MissionPause.title` reads it from
there once P713 adds them). DEV MENU shows only in a debug build.

**The banner gap.** The green band runs from the lowest button to the top of the banner strip, with
its height in dp written on it (at least 16 dp; the test `test_mission_pause.gd` asserts it at all
six sizes, in both orientations). Sideways no banner stands (policy), and none stands under the
leave question; the note at the bottom left says so in those shots.

| Size | Pause menu (checklist) | Leave question | Convoy tap (card) |
|---|---|---|---|
| 1280x720 | ![](p710b_1280x720_pause.png) | ![](p710b_1280x720_leave.png) | ![](p710b_1280x720_convoy.png) |
| 2400x1080 | ![](p710b_2400x1080_pause.png) | ![](p710b_2400x1080_leave.png) | ![](p710b_2400x1080_convoy.png) |
| 2048x1536 | ![](p710b_2048x1536_pause.png) | ![](p710b_2048x1536_leave.png) | ![](p710b_2048x1536_convoy.png) |
| 720x1280 | ![](p710b_720x1280_pause.png) | ![](p710b_720x1280_leave.png) | ![](p710b_720x1280_convoy.png) |
| 1080x2400 | ![](p710b_1080x2400_pause.png) | ![](p710b_1080x2400_leave.png) | ![](p710b_1080x2400_convoy.png) |
| 1536x2048 | ![](p710b_1536x2048_pause.png) | ![](p710b_1536x2048_leave.png) | ![](p710b_1536x2048_convoy.png) |

Measured gaps upright: 720x1280 581 dp, 1080x2400 145 dp, 1536x2048 325 dp.

What to check: every objective that is not hidden is a line with its glyph and its word (DONE,
FAILED, BONUS: never colour alone) and its progress, the same line as on the card; the hidden one
("Hold the yard") has none. LEAVE MISSION asks first. A tap on a convoy row puts its line on the
card's top line and opens the card; the newest message comes back when the card folds.

## New strings (all for Michael's copy check)

| Key | Words | Where | Status |
|---|---|---|---|
| `mission.pause.kicker` | MISSION | pause card's kicker | Michael's call |
| `mission.pause.leave` | LEAVE MISSION | the Exit button in a mission | Michael's call |
| `mission.pause.leave_question` | LEAVE THE MISSION? | the question's title | **Michael's call** (the leave line) |
| `mission.pause.leave_detail` | It starts over next time. | the question's line | **Michael's call** (the leave line) |
| `mission.pause.leave_yes` | LEAVE | the question's yes button (no: KEEP PLAYING, existing) | Michael's call |
| `mission.card.convoy` | This convoy drives itself. | the card's top line after a convoy tap | **Michael's call** |
| HOW_TO_PLAY `later-missions-restart` (P710b) | Pause in a mission: … LEAVE MISSION … "Leave the mission? It starts over next time." KEEP PLAYING goes back; LEAVE ends the try and opens the Missions screen. A mission you leave halfway pays no XP and is not kept for Continue: the next time it starts from the beginning | docs/HOW_TO_PLAY.md | **Michael's call** |
| HOW_TO_PLAY `later-missions-objectives` (in **P710a**, #960) | Look at the objective card in a mission: Not shown yet (missions come with their first chapter): a card near the top of the screen lists the mission's objectives, one line each, with a mark and a word for its state (DONE, FAILED, BONUS) and how far you are, for example "Rescued 2 of 4" or a timer such as "4:12". A goal to destroy an enemy group counts only the targets you see or remember. The card opens at the start and when an objective changes, and folds into a small tab with how many main objectives are done (for example 1/3) after a few seconds of play (`card_fold_ms` in `data/missions/hud_settings.tres`); tap the tab to open or fold it. A touch on the card goes through to the map, and it hides while the game is paused | docs/HOW_TO_PLAY.md | **Michael's call** |
| HOW_TO_PLAY `later-missions-messages` (in **P710a**, #960) | Read a message in a mission: Not shown yet: messages from your side's commander show on the objective card's top line, signed with the commander's name, and open the card when they come | docs/HOW_TO_PLAY.md | **Michael's call** |

The plan's line "Leave the mission? It starts over next time." is split into the question's title
(caps, as every pause question) and its line.
