# ADR 0056: Single-player missions on fixed maps

**In short, for Michael:**
- **Missions you can win.** A mission is a match on a hand-built map with its own goals: build
  something, collect credits, hold a ridge for five minutes, get the tankers across a river,
  destroy one named building, or wipe out the enemy base. Each mission has a short briefing, its
  goals on the screen during the battle and a result screen that ticks them off.
- **Chapter 1 has six missions** for Ironward, from easy to hard, with an original story (below).
  They unlock one after another. Each mission gives up to three stars: one for winning, one for
  the bonus goals, one for winning fast.
- **Everything is data.** Goals, timers, waves, reinforcements and messages are written in the
  mission's data file, not in code. The enemy is the computer opponent you already know, set up per
  mission (its level, how much it may build, its starting base), plus scripted waves.
- **Fair and replayable.** The mission rules run inside the simulation, so a replay, a resumed
  match and a test bot all play the mission exactly the same way. A bot clears every mission in
  the build's tests, and another test makes sure each mission can be lost.
- **Fixed maps** only for missions (your words of 2026-11-28). Four of the six maps use the new
  high ground, bridges and woods, so they wait for the landscape work; two are flat and can be
  built first.
- **No new ad places.** Missions follow the skirmish rules. You decide the details (question 9).
- You decide 12 questions at the end. Every one has a recommended answer, always option A.

Status: **proposed, 2026-11-29.** Written by the architect in row P700 on branch
`claude/p700-missions-plan` (base `main` at 8fab5b48). Plan: `docs/plans/2026-11-29-missions.md`
(rows P700-P719). Questions 1 to 12 at the end.

**Michael's request** (through the lead, translated from Danish):
1. 2026-11-29: "Can you start a parallel agent that makes missions for the game that can be
   completed?"
2. 2026-11-28: "Fixed maps are only for when we build mission maps." (ADR 0055 §13.)

**Scope conflict.** `docs/GDD.md` ends with "Not in version 1: Online multiplayer, campaign, naval
units, map editor." This request moves missions into version 1. This ADR proposes that a first
chapter of missions ships with the game, and that a full story campaign (more chapters, cut-scenes,
voices, a world map) stays out of version 1 (question 1). The GDD edit and the ROADMAP phase are in
the plan ("GDD and ROADMAP edits") and are applied in row P700 when this ADR is accepted.

**Amends** (dated notes placed when this ADR is accepted; no accepted line is rewritten):
- ADR 0007 §1 and the hash lists: `STATE_FORMAT` 9, a new hashed section `mission` (§6).
- ADR 0042 §1 and §6: the save gains a section `missions`; `MatchSetup.VERSION` 2 carries the
  mission id; a mission resumes like a skirmish (§10, question 10).
- ADR 0044 §1: missions reuse the lesson machinery listed in §1; lessons are unchanged.
- ADR 0045 §2: a mission award (§10, question 6).
- ADR 0054 §2: two trophy kinds appended, `MISSIONS` and `STARS` (§10, question 7).
- `docs/GDD.md` "Not in version 1" and a new section "Missions"; `docs/ROADMAP.md` a new Phase 5b.

**Holds unchanged:** the sim/view split, the 15 Hz integer tick, `DetRandom` only, Commands only
for humans and AI (no new Command type), balance numbers in `data/`, ADR 0020's rule that the AI
reads the World only through `PlayerView`, ADR 0055 §11 (no map id in `game/ai`), the tutorial and
its lessons, the skirmish flow and the generator.

## Context
- **What a match can already do.** A `ScenarioDef` holds the map, the spawns (units and complete
  buildings for any player, neutral rows for owner 0), the rules, the factions and `orders`
  (`OrderDef`: an order at a fixed tick, turned into an ordinary Command by `ScenarioOrders` and
  recorded like a player's, ADR 0007 §9). The end of a match is one rule, `Outcome.run`: a player
  who once had a producer and has none left is defeated; the last one standing wins.
- **What the tutorial built (ADR 0044, ADR 0048).** A lesson is a match of its own scenario on a
  small fixed map with a fixed seed. Its enemy is `TutorialAi`: a scripted `AiController` from
  `TutorialScriptDef` steps (triggers TICK, ENEMY_NEAR, ENEMY_SEEN, OWN_AT_LEAST, OWN_AT_MOST,
  CREDITS, BEAT; actions QUEUE, ATTACK_MOVE, MOVE, STOP), which reads only its `PlayerView` and
  sends Commands. The goals of a lesson are beats judged Node-side by `TutorialDirector` and
  `TutorialConditions` from the snapshot and the UI state; the director never writes the sim. The
  card docks by `GuideDock.place`. The words live in `data/tutorial/text_en.tres`
  (`TutorialTextDef`, `{type_id}` names). `MenuFlow.finish_lesson` scores a lesson once.
  `TutorialBot` plays every lesson headless.
- **Why the lesson model is not enough for missions.** A lesson ends when the player finishes its
  beats; nothing in the sim knows the lesson's goals, so a replay or a resume cannot tell whether
  the lesson was won. A mission must end in the sim: "the convoy arrived" or "the timer ran out"
  decides the winner, stops all Commands (`match_end_tick`) and must be the same in a replay, a
  resume and a future multiplayer game. Reinforcements and waves that appear out of nowhere are not
  a player action either: no Command can create units.
- **Enemy behaviour today.** `OpponentAi` plays a whole base from an `OpponentDef` and an
  `AiDifficultyDef` (reaction, build tiers, `refineries_max`, `factories_max`, `defences_max`,
  wave timing and strength, all-in tick, strike use, income percent). Its home squad takes every
  own combat unit but the scout. `AiFactory` picks `TutorialAi` for a `TutorialScriptDef`.
- **Meta today.** `Progression` (`game/meta/progression_service.gd`) is the one writer of XP,
  lessons paid, the `career` section and the trophies (ADR 0054). `MatchSummary` is built from the
  last snapshot. Lessons pay `lesson_xp` once. The interstitial counts only skirmishes; lessons
  never touch ads.
- **Maps.** ADR 0055 gives two heights with cliffs and ramps, woods, houses, bridges and fords,
  validated by `MapRelief.validate`. In flight: P687/P687b lifted objects, P686b ramps drawn, P689b
  props, P691 the showcase map with `walls_enabled` on in the main scene, P693c/P694/P695 the
  generator's features and wiring. Today's straight rock lines and rings must not be used on a
  new map: once walls are on they show as the man-made rings Michael rejected (ADR 0055 §13).
- **Budget.** 150 units at 60 fps on the 2021 phone; no allocation in per-row loops; the sim's
  cost per tick is pinned by the perf suites.

## Decision

### 1. A mission is a scenario plus two data files
- **The sim part** is a new `MissionRulesDef` on the scenario: `ScenarioDef.mission` (null for
  every existing scenario, so nothing else changes). It holds the areas, the groups, the
  objectives and the triggers of §3 to §5. `World.from_scenario` copies it into int arrays on the
  main thread, as it copies the type tables; nothing in the sim keeps the Resource (ADR 0012 §2).
- **The menu part** is a `MissionDef` (`game/meta/`, one file per mission in `data/missions/`):
  the stable `id` (a save key forever: `c1m1` to `c1m6`), the chapter and its place in it, the
  title, hook and briefing text keys, the scenario path, the local seat and side, the opponents
  and their levels (`AiDef` and `AiDifficultyDef` per seat, as `MatchSetup` takes them), the match
  seed, the par time for the third star (`par_ticks`) and the XP (question 6). A
  `MissionCatalog` (`data/missions/catalog.tres`) lists the chapters in order.
- **Files of a mission `<id>`:** `data/missions/<id>.tres` (MissionDef),
  `data/scenarios/mission_<id>.tres` (the scenario with its `MissionRulesDef` as a sub-resource),
  `data/maps/mission_<id>.tres`, the enemy's defs in `data/missions/ai/` (data copies, no code),
  the words in `data/missions/text_en.tres`, the test bot in `tests/missions/bots/<id>.tres`.
  `balance.yml` ignores `data/missions/**`, `data/maps/mission_*` and `data/scenarios/mission_*`
  (the pattern of P509 for the tutorial), so a mission edit starts no balance run.
- **What it reuses from the tutorial:** the scenario format and its fixed seed, `TutorialAi` as a
  scripted enemy, `GuideDock.place` for the objective card (§11), the words table and its
  `{type_id}` pattern (§12), the `MapPreview` of the map select, `MenuFlow`'s non-skirmish path,
  and the bot run (§14). It does not reuse the beats: a mission has no coach marks and no ring in
  version 1. The tutorial teaches the controls; a mission's first messages say what to do.

### 2. Where the script runs: a trigger table inside the sim
**Decision: the mission's rules run in `Sim.step`, as a sim module `Mission`
(`game/sim/Mission.gd`), inside the PRODUCTION phase, after `Production.run` and before
`Outcome.run`.** Its state is in the state hash. There is no Node-side mission director.
- **Why.** Ending the match, spawning reinforcements, revealing the map and keeping score are game
  rules, like production spawning a unit at a rally point. Rules belong in the sim. A replay
  rebuilds the World from the scenario path, so the same rules fire on the same ticks with nothing
  in the command log; a resume (ADR 0042 §6, replaying the log) and a future multiplayer peer get
  the same result for free.
- **Commands stay the only way humans and AI act.** The mission is neither: it is the scenario.
  No new Command type is added, no player can send a mission action, and the mission never orders
  a unit of the local player (a data test checks it; a reinforcement of the player's only gets a
  MOVE to its arrival tile at spawn, as a produced unit gets its rally point).
- **No new probe phase.** `Mission.run` sits inside the PRODUCTION mark, as `Strike.run` sits
  inside FIRE. `SimProbe.Phase` and its `COUNT` are unchanged. No kernel: `Mission` is GDScript
  only, like `Outcome` and `Production`, and `test_sim_purity` covers it.
- **Cadence.** Conditions are checked every `check_period_ticks` (a field of `MissionRulesDef`,
  default 5, a data test keeps it in 1 to 15) at a fixed offset of the tick, so most ticks cost one
  comparison. Timers count in ticks and fire on the first check at or after their tick. The field
  lives in the mission data, not in `data/rules.tres`, so no `RULE_SCALARS` count moves and no
  balance run starts.
- **Order inside a check** (all ascending, no randomness): areas counted once (one pass over the
  rows, see §7), then triggers in index order (each fires its actions in order), then objectives
  in index order, then the end test: a lose condition first, then the win. A mission end on the
  same tick as a standard defeat therefore takes precedence (`Outcome.run` returns at once when
  `match_end_tick` is set).
- **Rejected alternatives** are listed at the end: a Node-side director, the director as an AI
  seat, mission orders recorded as Commands, and script files per mission.

### 3. Areas and groups
- **An area** is a rectangle of tiles (`MissionAreaDef`: id, origin tile, size). At most 8 per
  mission. The data test keeps it inside the map and requires at least one cell a ground unit can
  reach from the local player's start (a BFS over `move_cost` for TRACKED, at test time only).
- **A group** is a named set of rows (`MissionGroupDef`: id, owner). Rows join a group in two ways:
  a scenario spawn names it (`SpawnDef.group: StringName`, new, empty by default, so no shipped
  spawn changes), or a SPAWN action of §5 creates them. At load, `WorldLoad` writes the ids of the
  spawned rows into the group table; ids are monotonic and never reused, so an id is the group's
  handle for the whole match. At most 16 groups and 64 member ids per mission; the table is sized
  at load from the data (the spawns' counts), never resized in a tick.
- A **named target** ("destroy the Relay Post") is a group of one building. An **escort** ("the
  three tankers") is a group of units.

### 4. Objectives (all data, `MissionObjectiveDef`)
Each objective has an id, a text key, a **role** (`PRIMARY`, `BONUS` or `FAIL`), a kind with its
parameters, and `starts_hidden` (true: a trigger activates it). Its hashed state is one of HIDDEN,
ACTIVE, DONE or FAILED plus one progress int. The kinds:

| Kind | Parameters | DONE when | Use |
| --- | --- | --- | --- |
| `DESTROY_ALL` | owner, buildings only (bool), area (optional) | no row of the owner (or no building) with hp above 0 is left (in the area) | "destroy every Facet building" |
| `DESTROY_GROUP` | group | no member of the group is alive | a named target |
| `SURVIVE` | ticks | the tick reaches the objective's start tick + ticks | "hold out for 5 minutes" |
| `HOLD_AREA` | area, ticks, consecutive (bool) | the local player has a unit in the area and no enemy has one for `ticks` (in a row when `consecutive`; a contested check pauses, an enemy-held one resets) | capture or hold |
| `REACH_AREA` | group or type, count, area | at least `count` living members (or own rows of the type) stand in the area | escort, move there |
| `COLLECT` | credits | the player's `stat_harvested` since the start is at least `credits` | "collect 1,500 credits" |
| `BUILD` | type, count | the player owns at least `count` complete rows of the type (`build_left == 0`) | "build a Turbine Hall" |
| `KEEP_GROUP` | group, count | (a `FAIL` or `BONUS` kind) FAILED when fewer than `count` members are alive | protect, "lose no tanker" |
| `TIME_LIMIT` | ticks | (a `FAIL` kind) FAILED when the tick passes start + ticks before the win | "before the Dusk Array charges" |
| `AREA_LOST` | area, ticks | (a `FAIL` kind) FAILED when an enemy holds the area for `ticks` | "do not let them take the ridge" |

- **Win:** every PRIMARY objective is DONE (a hidden primary must first be activated, so primaries
  can follow one another). **Lose:** any FAIL objective is FAILED, or any PRIMARY is FAILED (a
  trigger may fail one, §5). **BONUS** objectives never end the match; they count for the second
  star. The standard rule of `Outcome.run` stays on in every mission: losing your last producer
  still loses, and an enemy with no producer left is still beaten (a win even if a primary is
  open; the data test warns when a mission's primaries could be left open that way, and the
  mission's author makes the enemy's producers part of the goal or gives the enemy none).
- **The end.** A mission win writes `winner` = the local player and `match_end_tick` = tick + 1,
  and marks the other players defeated on that tick; a loss writes the enemy (player 2) as the
  winner. From then on every Command is dropped, as today. `MatchSummary` and the result screen
  read the outcome as for a skirmish.
- **Every number** (ticks, counts, credits) is in the mission's `.tres` (CLAUDE.md rule 5).

### 5. Triggers and scripted events (`MissionTriggerDef`, `MissionActionDef`)
A trigger is a condition, an optional `after` (another trigger that must have fired) with a delay
in ticks, `repeat` (0 = once; above 0 = the cooldown in ticks between firings, with a `max_fires`)
and a list of actions run in order when it fires. Conditions:
- `TICK` (at least t), `AREA_ENTERED` (at least n rows of an owner, optionally of one type, in an
  area), `GROUP_LOST` (a group has at most n members alive), `OBJECTIVE` (an objective is DONE or
  FAILED), `FLAG` (a mission flag is set), `OWN_COUNT` (a player owns at least n rows of a type).

Actions:
- `SPAWN`: a list of `SpawnDef` entries (units only in version 1; no jitter, a data test enforces
  0, so no random number is drawn) appears at an arrival tile, joins a group, and gets an
  **arrival order**: MOVE (or, for an enemy group, ATTACK_MOVE) to a tile, written the way the
  unit-group commands write an order (`order`, goal, `group_cell` -1, `Movement.reset_nav`). A
  full table counts `spawn_refused`, as production does. This is "reinforcements arrive" and "an
  enemy attack wave".
- `ORDER`: gives a group that is not the local player's a MOVE, ATTACK_MOVE or STOP to a tile, by
  the same helper. "The bridge guards attack."
- `REVEAL`: marks an area explored for a player (the terrain and the buildings seen from then on;
  no live vision) and flags that player's fog for a full redraw, so the view picks it up through
  the snapshot's dirty lists. "A map reveal."
- `MESSAGE`: appends a message id to a ring of the last 4 (id, tick) in the hashed state. The view
  shows it (§11). The sim holds only the int; the text key is in the `MissionRulesDef` the view
  reads.
- `SET_FLAG` (one of 16 flags), `OBJECTIVE` (activate, complete or fail one), `CREDITS` (give a
  player credits), `ALLOW` (open or close a building or unit type for a player, §7), `END` (win or
  lose at once).
- **Determinism.** Triggers fire in index order, actions in list order; an action that cannot act
  (a dead group, a full table) does nothing and the trigger still counts as fired. No action reads
  a Resource, a clock or a random number.

### 6. Hashes, formats and goldens
- **Hashed state** (`MISSION_ARRAYS`, its own section `mission`, `HASH_OTHER_SECTIONS` 10): the
  objective states and progress, the trigger fire counts and last ticks, the flags, the group
  member ids, the message ring, the per-player allowed types (§7), the objectives' start ticks.
- **Definitions** (`MISSION_DEF_ARRAYS`): the copied areas, groups, objectives, triggers and
  actions, fed into `defs_hash` with the type tables. A replay of another mission version is
  refused by the existing `defs_hash` check.
- **Derived** (`UNHASHED`): the per-check area counts, rebuilt each check from the rows.
- **`STATE_FORMAT` 9, one re-pin under named exception 29** (P701). A new section changes the hash
  of every World, also one without a mission, so every golden moves once with no run or rule
  change: `golden_hex`, `bases_golden_hex` and the frozen-scenario and replay hashes, the same list
  as P681's exception 27. Feeding the section only when a mission exists would keep the goldens
  but is a special case in the hash walk; ADR 0055 §15 rejected the same idea. Exception 28 stays
  P692's (ADR 0055); whichever of P692 and P701 merges second re-pins on top of the first. Next
  free after this ADR: 30.
- The coverage test fails on an unlisted array, so every new array is in exactly one list.
- **No new `World.Stat`.** A stat would move `STAT_COUNT` in `native/sim_kernels/bind/
  world_access.h` and make the row a native one. The mission's cost is pinned by a bound test
  instead (§7).

### 7. Cost, build limits and the budget
- **Per check:** one pass over the rows if any active condition or objective names an area
  (rows x areas, at most 150 x 8 comparisons, on aliased arrays, no allocation), plus at most 16
  groups x their ids looked up by id. Every other tick: one comparison. Allocation only at event
  cadence: a SPAWN's rows and group ids (the group table is pre-sized), a REVEAL's dirty mark.
- **Units:** a data test keeps the scenario's spawns plus every SPAWN action's units under 110
  rows per side, so production keeps room inside the 150-unit budget.
- **Build limits** (the enemy's "build limits" and the player's step-by-step chapter): a per player
  per type byte `allowed` (hashed, all 1 without a mission), set from `MissionRulesDef.forbidden`
  at load and changed by `ALLOW`. `Production.apply_queue` and `apply_place` refuse a forbidden
  type (dropped and counted, like any refused Command). `PlayerView` exposes the player's own
  allowed types, so the AI never sends a refused QUEUE. The build drawer shows a forbidden card
  locked, with the word LOCKED, never colour alone.

### 8. The enemy
- **The existing controllers, set up per mission, no map-specific code** (ADR 0055 §11 holds; a
  grep test asserts no mission or map id in `game/ai`):
  - `OpponentAi` with a mission's own `AiDifficultyDef` copy (reaction, waves, all-in tick,
    `factories_max`, `defences_max`, `refineries_max`, strike use, income) and its `OpponentDef`;
    its starting base is the scenario's spawns.
  - `TutorialAi` for scripted enemies with no economy (patrols, a guard group that waits).
  - The scripted waves and ambushes are the sim's `SPAWN` and `ORDER` actions (§5).
- **Changes in `game/ai` (P706, small):**
  - `PlayerView` shows the public mission state: the flags, the objectives' states and the areas
    (the player sees them on the HUD, so the AI may know them), and, for the player's own rows
    only, whether a row is in a mission group with an arrival or `ORDER` order still running.
  - `OpponentAi` leaves those rows alone until they are idle; then they join its home squad. So a
    scripted wave is not called home halfway.
  - `OpponentAi` skips forbidden types (§7).
  - `TutorialAi` gains a trigger `FLAG` and `OBJECTIVE` and an action `PLACE` (through
    `PlacementSpiral`, as `AiEconomy` places), appended to its enums. That serves mission enemies
    ("build a Rail Battery when the player crosses the river") and the test bot (§14).

### 9. Maps
- **Fixed maps per mission** in `data/maps/mission_<id>.tres`, 40 x 40 to 56 x 56 (small enough
  for a phone mission of 6-15 minutes), on the standard terrain set and ADR 0055's relief where it
  helps (question 11): plateaus and ramps for a ridge to hold, a river with a bridge and a ford
  for an escort, woods and houses for cover and chokes. `MapDef.relief` on for those maps. No
  straight rock lines or rings (ADR 0055 §13); rock only as relief, water and woods as obstacles
  on flat maps.
- **Who builds them:** gameplay-dev, by hand in the `rows` and `heights` text, with a written
  workflow (`docs/MISSION_AUTHORING.md`, row P713). An optional start: a developer script freezes a
  generator map (a map code) into a `MapDef` file for hand editing (after P694); the frozen file
  no longer depends on `MapGen.VERSION`.
- **Validation:** `MapRelief.validate` and the existing map checks, plus the mission data test:
  every spawn and arrival tile passable for its move class, every area inside the map and
  reachable, groups' rows on their owner's side, the unit budget of §7, every text key present,
  no jitter, no ORDER on the local player's group.
- Missions are not symmetric and are not in the fairness test.

### 10. Progression, save and rewards
- **Unlock in order:** the first mission of chapter 1 is open from the start (question 5); each
  later one opens when the one before it is won.
- **Stars** (question 4): 1 for the win, 1 more when every BONUS objective is DONE, 1 more for a
  win within `par_ticks`. Stars are worked out Node-side from the end snapshot (objective states
  and the tick) and the `MissionDef`; they are not sim state. The best result per mission is kept.
- **Save:** a new section `missions`, owned by `Progression` through a `MissionProgress` class
  (the pattern of ADR 0054 §4): `format` 1, `stars` (mission id -> best stars 0-3), `best_ticks`
  (mission id -> fastest win), `paid` (mission ids whose first win paid) and `stars_paid` (mission
  id -> stars paid). Ints clamped on read, unknown keys carried through, no save version bump, no
  dates. An award writes `missions` and `progress` in the same frame.
- **XP** (question 6): the first win pays `mission_xp` (120) once, and each star the first time it
  is earned pays `star_xp` (30) once; a loss, a surrender or a replay of a cleared mission pays
  nothing more. Both numbers in `data/meta/progression.tres`. Missions do not count in the
  skirmish career (`finished`, `wins`, the wins grid).
- **Trophies** (question 7): `TrophyDef.Kind` appends `MISSIONS` (every listed mission won) and
  `STARS` (at least n stars in total), checked from saved state like the other state kinds (so
  they can be back-filled). The proposed two: "Chapter One" (all six won) and "Full Marks" (all 18
  stars). No XP and no cosmetic (ADR 0054 §6).
- **The summary:** `MatchSummary` gains `mission_id`, the objective states and `bonus_done`;
  `Progression.award_match` takes the mission branch when `mission_id` is set.
- **Setup and resume:** `MatchSetup` gains `mission_id` (`VERSION` 2; a version-1 dictionary reads
  as no mission). A mission resumes like a skirmish (question 10): the log is replayed and the sim
  rules re-fire the same way. A mission never takes the start-credits bonus.

### 11. The player's screens
- **The Missions screen** (from the main menu, question 8): one big row per mission (at least 64
  dp tall, the whole row is the button), with its number, title and stars. One row is marked NEXT
  and carries a "PLAY ›" tag: the first unwon unlocked mission. A won row shows its stars as
  glyphs and a number ("2/3"), a locked row shows a lock glyph and "Win mission 2 first" in the row
  itself, so a tap on it explains and goes nowhere. One column in both orientations; the chapter's
  title and hook at the top. No other control competes with the rows, which answers the Skirmish
  screen's "not intuitive" note.
- **The briefing** (a tap on an open row): the title, the hook and the briefing text (at most
  about 60 words), the objectives (primary first, then BONUS, each with its word), the map preview
  (today's `MapPreview` with the starts and the mission's areas outlined), the player's side and
  the enemy's, and one primary START button at the bottom right of the safe area (upright: full
  width at the bottom), plus the back link. The best stars and time show when the mission was won.
- **The objective card in battle:** docked where the tutorial's card docks (`GuideDock.place`,
  ADR 0048 §1), so it never covers the corners. It folds to a 48 dp tab showing "1/3" (primaries
  done of all shown) and unfolds on the mission start, a new or changed objective and a message;
  it folds again after `card_fold_ms` (data, `data/missions/hud_settings.tres`) or a tap on the
  tab. Each line carries its state as a glyph and a word (DONE, FAILED, BONUS), never colour
  alone; a timer reads "4:12" and its text changes only when the second does. Messages show on the
  card's top line with the tutorial's radio chirp. The card body passes touches through
  (`MOUSE_FILTER_PASS`); only the tab takes a tap. Reduced effects: no slide, no blink. The pause
  menu lists all objectives.
- **Markers in the world:** an active objective's area is outlined on the ground and on the radar
  (the mission tells the player where); a named target gets a ring only while the player sees it
  or remembers it (last-seen), so the fog rules hold.
- **The result screen** for a mission: VICTORY or DEFEAT, the objectives ticked, the stars (a new
  star marked NEW), the XP box as today, and the buttons NEXT MISSION (after a win with a next
  mission), RETRY and MISSIONS. Trophy lines as ADR 0054 §7.
- All of it in portrait and landscape at the six sizes of ADR 0015 §6, inside the safe areas,
  touch targets at least 48 dp.

### 12. Words
- English text in `data/missions/text_en.tres` with the `TutorialTextDef` script (keys and words),
  registered by a `MissionText` class (the pattern of `TutorialText`): one string per key, keys
  `mission.<id>.title`, `.hook`, `.brief`, `.obj.<objective id>`, `.msg.<message id>`, and
  `mission.chapter.<n>.title` and `.hook`. A unit or building is named as `{type_id}`, so a rename
  in `data/units/` reaches the text. The menu words (button labels) use the `MenuText` pattern.
  Translations later add tables per locale, as for the tutorial.
- Text only, no voice; the sender line reads "FIELD COMMAND" (question 12).

### 13. Ads (question 9 decides)
Recommended: missions follow the skirmish rules.
- No ad on the battle screen, except the approved banner at the foot of the open pause menu.
- Leaving a finished mission's result (win or loss), the capped post-match interstitial may show
  (`MenuFlow` counts a mission as a match for the caps, as it counts a skirmish); never on the
  Missions screen, the briefing or a START.
- No start-credits bonus in a mission (it would change the stars).
- The existing Double XP offer shows only when the award paid XP.
- No new rewarded offer at launch. Options B and C (a rewarded hint, a rewarded retry bonus) are
  in question 9 and would be later rows.

### 14. Tests (what is proven headless)
- **Sim (gdUnit4):** every objective kind and every trigger condition and action on crafted
  worlds; the order inside a check (lose before win, triggers before objectives); the cadence; a
  spawn into a full table; REVEAL's explored cells and dirty flag; build limits refused in QUEUE
  and PLACE; the hash coverage of every new array; a World without a mission unchanged in
  behaviour (the re-pinned goldens, no other drift); the bound test of §7 (no allocation per tick,
  comparisons per check within rows x areas).
- **Determinism:** each mission played twice with its bot gives equal checkpoints; `Replay.play`
  of a mission reproduces the final hash with no mission action in the log; a resume halfway
  reproduces it; both sim implementations (`sim_impls.gd`) give the same hashes.
- **Each mission:** a **bot clears it** (`tests/missions/test_mission_clears.gd`): the mission's
  seed, SYNC, the bot on seat 1 (a `TutorialScriptDef` in `tests/missions/bots/`, with `PLACE` from
  §8; `OpponentAi` at a fixed level for the base missions), played to the end within a tick cap;
  the winner is player 1 and every primary objective is DONE. A **loss test** per mission: a
  passive or reckless bot loses by the mission's lose condition (the timer, the lost group, the
  lost ridge or the lost base) before the cap.
- **Data:** the mission data test of §9; the catalog (ids unique, save-safe, chapters in order,
  every mission's scenario, opponents and text present).
- **Meta and UI:** unlock order, stars, XP once, the save section round trip and carry-through;
  the screens at the six sizes and in both orientations; the card's dock and fold; the result
  buttons.
- **Not in a session:** no balance run. The Actions job of the plan (P718) plays each mission's bot
  on a few seeds and reports win and length; the lead reads it.
- **Not headless:** the look and the feel (Michael's phone gate).

### 15. Chapter 1: "The Treadline" (questions 2 and 3)
Original story, both factions as the GDD describes them; no names, plot beats or titles from any
other game. Hook of the chapter: *A long dry season has emptied Ironward's old wells. The deep
fields lie beyond the Treadline, the worn strip of highland where Facet has raised its wind parks.
Field Command sends you to open the way.*

| # | Id | Title | Hook | Goal (one line) | Teaches | Map |
| --- | --- | --- | --- | --- | --- | --- |
| 1 | `c1m1` | Cold Start | An abandoned Ironward pump camp at the edge of the Treadline must run again before the frost. | Build a Turbine Hall and an Oil Works, then collect 1,500 credits. Bonus: lose no unit. | `BUILD`, `COLLECT`, the objective card; a small Facet scout party at 3:00 | flat, 40 x 40, a lake and woods |
| 2 | `c1m2` | Ridge Watch | Facet survey teams are heading for the ridge above the camp; from up there they would see every move. | Take the ridge and hold it for 5 minutes against three waves. Bonus: lose no Redoubt. | `HOLD_AREA`, `SURVIVE`, `AREA_LOST`, timed waves, high ground | relief: a plateau with two ramps |
| 3 | `c1m3` | Ford Run | The camp's oil must reach the forward depot across the river, and the bridge is watched. | Get at least 2 of the 3 tankers to the depot. Bonus: all three arrive. | `REACH_AREA`, `KEEP_GROUP`, an ambush on entering an area, reinforcements | relief: a river, a bridge, a ford, woods |
| 4 | `c1m4` | Silent Relay | A Facet Relay Post on the far hill guides their Dusk Array. Silence it before the array is charged. | Destroy the Relay Post within 8 minutes. Bonus: destroy both Rail Batteries. | `DESTROY_GROUP`, `TIME_LIMIT`, a map reveal when your scout reaches the watch point | flat, 48 x 48, lakes and woods |
| 5 | `c1m5` | Wind Gap | The only road through the Treadline runs through a gap held by a Facet wind park. | Capture the gap, then destroy every Facet building in it. Bonus: keep your Heavy Yard standing. | objectives in sequence, a counter-attack on capture, a limited enemy base (`OpponentAi`) | relief: a pass between two plateaus |
| 6 | `c1m6` | The Treadline | Facet's forward base guards the deep fields; Field Command wants the line held for good. | Destroy every Facet building. Bonus: your Rigworks is never destroyed. | the whole game against a full enemy base | relief: 56 x 56, plateaus, a river, woods, houses |

Par times (the third star) are set from the Actions job's bot lengths in the content rows, rounded
up, in data. All titles go on Phase 7's trademark screening list with the other names.

## Consequences
- Missions become possible with no new Command, no kernel change and no new probe phase; the
  sim gains one module, one hashed section and one re-pin (exception 29).
- Every later mission is data: a map, a scenario with its rules, a menu file, words and a bot.
  A chapter 2 is content rows only, unless it needs a new objective kind (an append to the enums).
- The AI gains two small mission facts in `PlayerView` and a `PLACE` step for `TutorialAi`, which
  also make scripted lessons richer.
- Four of the six missions wait for the relief look gate (P691) and the props (P689b); the sim,
  meta and UI rows and the two flat missions do not.
- About 19 PRs after this one; ROADMAP gets Phase 5b. Phase 6 and 7 move back by the content
  rows unless they run in parallel (they share only `MenuFlow` and the result screen).
- The bot runs add test time (six missions of up to about 9,000 ticks headless). If the suite
  grows too slow for `verify.sh`, the bot runs move to their own CI job (P718), as the balance runs
  did.

## Alternatives considered
- **A Node-side mission director** (like `TutorialDirector`) that reads the snapshot and sends
  Commands. Rejected: it would need privileged Commands that create units, reveal the map and end
  the match, which any client could send in multiplayer; it reads the whole World, against ADR
  0020; and a replay or resume would depend on the director being rebuilt in the same frame order.
- **The director as an AI seat with its own `PlayerView`.** Rejected: a player's view cannot judge
  "the convoy arrived" in fog, and it still cannot spawn or end a match.
- **Mission orders as recorded Commands** (the `ScenarioOrders` path, collected by `MatchLoop`
  from a pending list the sim fills). Rejected: `Replay.play` builds no scenario orders because the
  log holds them, so the pending list must still be emptied by the sim on the same tick in a
  replay, which adds hashed state for no gain. The sim writing the order the way production writes
  a rally order is simpler and equally deterministic.
- **Script files per mission** (GDScript or a small language). Rejected: code per mission, harder
  to validate, and any clock or float would break determinism; CLAUDE.md wants data.
- **Missions judged only Node-side, as lessons are.** Rejected: the outcome would not be in the
  replay, the resume or a multiplayer game, and `match_end_tick` would never stop the Commands.
- **A new probe phase `MISSION`.** Rejected: a new id after MEMORY would run the end test after the
  tick's memory, and an id between PRODUCTION and MEMORY would need a renumbering, which the probe
  rules forbid. Inside PRODUCTION is enough for a check that costs nothing on most ticks.
- **A mission tag column on every row** instead of the group table. Rejected: a `ROW_ARRAYS`
  column costs every row and the compaction for a handful of rows per mission.
- **Missions on generated maps.** Rejected: Michael's rule of 2026-11-28; a mission's goals are
  placed on a known map.
- **Teams and allied AI players** (an enemy base and a separate raider seat). Not now: every other
  player is an enemy today, and alliances touch targeting, fog and the outcome. The scripted waves
  of §5 cover the need.
- **Per-mission difficulty choice** (question 4, C). Not recommended for version 1: three times the
  tuning and the bot runs.

## Questions for Michael
Each has options; **A is recommended**.
1. **Where missions go.** A: a new Phase 5b before launch: chapter 1 ships with the game; the GDD
   lets missions in and keeps "a full story campaign (more chapters, cut-scenes, voices)" out of
   version 1. B: after launch, as the first update.
2. **Chapter 1's side.** A: Ironward, the side the tutorial plays; Facet's side comes in a later
   chapter. B: Facet. C: the missions switch sides.
3. **Chapter 1's missions.** A: the six of §15 as written (titles and stories). B: four
   (without Ford Run and Wind Gap). C: eight (two more of your choice).
4. **Difficulty and stars.** A: one tuned difficulty per mission; up to three stars (win, all bonus
   goals, a fast win). B: A, but only a DONE mark, no stars. C: Easy, Normal and Hard per mission,
   with stars per level.
5. **Unlocking.** A: mission 1 is open from the start; each next one opens when the one before is
   won. B: mission 1 opens after the Basics lesson. C: all open.
6. **XP.** A: the first win pays 120 XP, each star 30 XP the first time; losses and replays pay
   nothing. B: like a skirmish, every time (a loss pays too). C: no XP, stars only.
7. **Trophies.** A: two new ones, "Chapter One" (all six missions won) and "Full Marks" (all 18
   stars), no reward. B: none.
8. **Main menu.** A: a new MISSIONS item right under Continue, as the first item. B: under
   Skirmish. C: inside the Tutorial screen.
9. **Ads in missions.** A: as skirmish: the capped interstitial only after a finished mission,
   no start-credits bonus, Double XP only when XP was paid, no new rewarded offer. B: A plus a
   rewarded "Hint" after two losses (the whole map shown on the next try). C: A plus a rewarded
   "Retry with +500 credits" after a loss (no third star on that try).
10. **Leaving a mission halfway.** A: it resumes like a skirmish. B: it restarts, like a lesson.
11. **Map look.** A: missions 2, 3, 5 and 6 use high ground, bridges and woods and wait for the
    landscape's look gate; missions 1 and 4 are flat and come first. B: all six flat now, relief
    later.
12. **Who speaks.** A: text only, signed "FIELD COMMAND", with the radio chirp; no named
    characters. B: one original named commander (a name to screen in Phase 7).
