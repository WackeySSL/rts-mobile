# P709 look page: the mission briefing (after Michael's "ret")

Proof only (not for main). Branch `claude/p709-mission-briefing`. The menu at the six sizes of ADR
0015 §6, each on its phone's own UI profile, with the Missions screen and the briefing of mission 1
over it.

The scenario is a real skirmish map (Derrick) carrying the P701 rig's mission. The rig's places are
moved onto the map for the shots, which is why place 2 lies next to your start. The hook, the
briefing and the objective words are **stand-ins** (P713 writes the real ones). The title (COLD
START) and the commander's name are the approved words.

**Michael's "ret" (2026-12-01):** "I can't see where I start, where I have to go or what I'm
looking at" and "START MISSION or ACCEPT MISSION". What changed:
- **Where you start:** a pin in your team colour with a **YOU** tag on a dark plate beside it. The
  enemy's start has an **ENEMY** tag. Shape and word, not colour alone.
- **Where you go:** each place a shown objective sends you to has a **numbered marker** (28 dp
  across, the number at body size). The same number stands in front of that objective in the
  list. A **dashed line** runs from YOU to marker 1, the first main objective's place.
  - An objective with no place on the map (destroy a target you have not seen, keep a squad alive)
    has no number.
  - A hidden objective never has a number.
  - Markers that would cover each other or a pin step aside, inside the picture.
- **What the picture is:** the ground is dimmed, flattened and less saturated, so the markers
  stand out. Water and high ground still read as such.
- **The button** reads **START MISSION**. It stays in the footer bar, the one primary action at
  every size.
- The skirmish's map preview is unchanged; a test pins its pixels.

| Size | Not won yet | Won (best stars and time) |
|---|---|---|
| 1280x720 | ![](p709_1280x720_new.png) | ![](p709_1280x720_won.png) |
| 2400x1080 | ![](p709_2400x1080_new.png) | |
| 2048x1536 | ![](p709_2048x1536_new.png) | |
| 720x1280 | ![](p709_720x1280_new.png) | |
| 1080x2400 | ![](p709_1080x2400_new.png) | ![](p709_1080x2400_won.png) |
| 1536x2048 | ![](p709_1536x2048_new.png) | |

The map at 1280x720, close up (2x):

![](p709_1280x720_map_closeup.png)

## New strings (for Michael's copy check)

| Key | Words | Where |
|---|---|---|
| `START MISSION` (MissionBriefing) | START MISSION | the button (Michael's option; ACCEPT MISSION was the other) |
| `Best time %d:%02d` (MissionBriefing) | Best time 4:12 | the fastest win, once won |
| HOW_TO_PLAY `later-missions-briefing` | Tap an open mission on the Missions screen: Not shown yet (missions come with their first chapter): the briefing shows the mission's title and its story line, and a map: a pin marked YOU where you start and one marked ENEMY where the enemy starts, a numbered marker on each place an objective sends you to, and a dashed line from YOU to marker 1. The objectives are listed under your commander's name and the briefing, the main ones first, then the conditions, then the bonus ones marked BONUS; an objective with a place on the map has the same number in front of it. Your side and the enemy's stand above them. Once you have won the mission, it also shows your best stars, such as 2/3, and your best time. START MISSION at the bottom starts the mission; the back link at the bottom left returns to the list. It works the same in portrait and in landscape and shows no ad | docs/HOW_TO_PLAY.md |
| HOW_TO_PLAY `later-missions-screen` (changed) | "A tap on an open row starts that mission." becomes "A tap on an open row opens that mission's briefing (see `later-missions-briefing`)." | docs/HOW_TO_PLAY.md |

**Reused, no new copy:**
- YOU and ENEMY on the map (the result screen's "You" / "Enemy" in capitals).
- IRONWARD and FACET with their emblems.
- BONUS.
- "2/3".
