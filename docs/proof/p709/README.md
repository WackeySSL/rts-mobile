# P709 look page: the mission briefing

Proof only (not for main). Branch `claude/p709-mission-briefing`. The menu at the six sizes of ADR
0015 §6, each with its phone's own UI profile, showing the Missions screen with the briefing of
mission 1 over it. The scenario is a real skirmish map (Derrick) carrying the P701 rig's mission,
with its places moved onto the map. The hook, the briefing text and the objective words are
**stand-ins** registered only for these shots (P713 writes the real ones). The title (COLD START)
and the commander's name are the approved words.

| Size | Not won yet | Won (best stars and time) |
|---|---|---|
| 1280x720 | ![](p709_1280x720_new.png) | ![](p709_1280x720_won.png) |
| 2400x1080 | ![](p709_2400x1080_new.png) | |
| 2048x1536 | ![](p709_2048x1536_new.png) | |
| 720x1280 | ![](p709_720x1280_new.png) | |
| 1080x2400 | ![](p709_1080x2400_new.png) | ![](p709_1080x2400_won.png) |
| 1536x2048 | ![](p709_1536x2048_new.png) | |

What to check:
- **START BATTLE** is the one primary action at every size: the solid amber bar at the bottom,
  beside the back link. It stays in the footer bar, so a long briefing that scrolls never hides it.
- The map picture shows each start (yours a square, the enemy's a plus: shape as well as colour) and
  outlines the places the shown objectives send you to. An area only a hidden objective names is
  never drawn, and nor is an item or a holding building.
- The sides: your emblem with "You · IRONWARD", the enemy's with "Enemy · FACET". Since the re-shoot they are in body text: the grey note style measured 6.4:1 against the ground but read faint.
- The map picture fills the room: sideways a square as tall as the space between the title and the footer (at most 46 % of the safe width); upright up to the column's width and 40 % of the height, so a tablet's is large too.
- The keep-alive condition shares the objective glyph with the main objectives, as on the objective card.
- The objectives in order: the main ones, then the conditions, then BONUS (marked with its word).
  A hidden objective has no line.
- Once won, the best stars (lit, with "2/3") and the best time.
- No ad is asked for on the briefing.

## New strings (for Michael's copy check)

| Key | Words | Where |
|---|---|---|
| `Best time %d:%02d` (MissionBriefing) | Best time 4:12 | the fastest win, once won |
| HOW_TO_PLAY `later-missions-briefing` | Tap an open mission on the Missions screen: Not shown yet (missions come with their first chapter): the briefing shows the mission's title and its story line, a picture of the map with each side's start and the places the objectives send you to outlined, your side and the enemy's, your commander's name over the briefing, and the objectives (the main ones first, then the conditions, then the bonus ones marked BONUS). Once you have won it, it also shows your best stars, such as 2/3, and your best time. START BATTLE at the bottom starts the mission; the back link at the bottom left returns to the list. It works the same in portrait and in landscape and shows no ad | docs/HOW_TO_PLAY.md |
| HOW_TO_PLAY `later-missions-screen` (changed) | "A tap on an open row starts that mission." becomes "A tap on an open row opens that mission's briefing (see `later-missions-briefing`)." | docs/HOW_TO_PLAY.md |

Reused, no new copy: START BATTLE (the map select's), "You" and "Enemy" (the result screen's),
IRONWARD and FACET with their emblems (the main menu's), BONUS (the objective card's), "2/3"
(the Missions screen's).
