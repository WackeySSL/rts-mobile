# ADR 0056: Single-player missions on fixed maps

**In short, for Michael:**
- **Two chapters at launch, one per side, six missions each.** Ironward plays "The Treadline",
  Facet plays "Still Air". The two stories run side by side in the same conflict, seen from
  opposite sides, and the missions are different, not mirrored copies (§19).
- **More kinds of mission.** Besides build, hold and destroy, a mission can ask you to **find and
  free captives** the enemy holds and lead them to a pick-up point, **find a hidden object** in the
  fog, the woods or a house and carry it home, **visit several points**, **set charges** on a
  target, **stay unseen**, **claim an abandoned vehicle**, or guard a **convoy** that drives itself.
  Within a chapter no two missions have the same main goal, and each mission teaches one new thing.
- **Everything is data.** Goals, timers, waves, captives, hidden objects and messages are in each
  mission's data file. The enemy is the computer opponent you know, set up per mission, plus
  scripted waves.
- **Fair and replayable.** The mission rules run inside the simulation, so a replay, a restart and
  a test bot play a mission the same way. A bot clears every mission in the build's tests, and
  another test checks that each mission can be lost. A mission left halfway starts over, like a
  lesson.
- **Two named commanders.** Each side's messages are signed by its own commander, proposed as
  Ada Ferrow (Ironward) and Teo Saarel (Facet); you can pick other names (§15). Text only.
- **Fixed maps** only for missions (your words of 2026-11-28). Five of the twelve maps are flat and
  can be built first; seven use the new high ground, bridges, woods and houses and wait for the
  landscape work.
- **Ads:** as in a skirmish, plus one rewarded offer after a lost mission, "Retry with +500
  credits", only when you tap it; that try cannot earn the third star (§16).
- Accepted 2026-11-29 with all your answers (questions at the end).

Status: **accepted, 2026-11-29** (revision 3). Michael answered questions 1 to 3 on 2026-11-29
(revision 2) and questions 4 to 15 the same day ("A til alle, C på 9, B på 10, B på 12, B på 13").
Written by the architect in row P700 on branch `claude/p700-missions-plan` (base `main` at
397f96f9, merged in). Plan: `docs/plans/2026-11-29-missions.md` (rows P700-P733). The answers are
in "Questions for Michael" at the end.

**Michael's request** (through the lead; quotes translated from Danish unless marked):
1. 2026-11-29: "Can you start a parallel agent that makes missions for the game that can be
   completed?"
2. 2026-11-28: "Fixed maps are only for when we build mission maps." (ADR 0055 §13.)
3. 2026-11-29, his answer to revision 1, verbatim: "Missioner skal være mere kreativ, det skal også
   være at man skal finde og rede folk som er taget til fange ved modstander. Man skal finde noget
   på banen. Osv. Missioner skal kunne spilles af begge hold og skal være forskellige, missioner
   skal udgives med lancering." In English: "Missions must be more creative. They should also
   include finding and rescuing people the enemy has taken prisoner, and finding something on the
   map, etc. Missions must be playable by both sides and be different, and missions ship at
   launch." The lead records it as question 1 A, a new answer to question 2 (a chapter per side,
   different missions) and a new answer to question 3 (more creative and more varied goals).
4. 2026-11-29, his answer to questions 4 to 15 of revision 2, verbatim: "A til alle, C på 9, B på
   10, B på 12, B på 13". In English: "A to all, C on 9, B on 10, B on 12, B on 13."

**Scope conflict, decided.** `docs/GDD.md` ends with "Not in version 1: Online multiplayer,
campaign, naval units, map editor." Michael's answer moves missions into version 1 (question 1 A):
two chapters, one per side, ship with the game. A full story campaign beyond them (more chapters,
cut-scenes, voices, a world map) stays out of version 1. The GDD edit and the ROADMAP Phase 5b are
in the plan ("GDD and ROADMAP edits") and are applied in row P700 when this ADR is accepted.

**Amends** (dated notes placed when this ADR is accepted; no accepted line is rewritten):
- ADR 0007 §1 and the hash lists: `STATE_FORMAT` 9, a new hashed section `mission` (§9).
- ADR 0036 §8: a passenger record may belong to a building that holds captives (§6); two more
  removal marks after `Carry.BOARDED`, `Mission.EXTRACTED` and `Mission.CLAIMED` (§6, §8).
- ADR 0042 §1 and §6: the save gains a section `missions`; `MatchSetup.VERSION` 2 carries the
  mission id for a restart; a mission is never resumed, like a lesson: `ResumeStore` writes no file
  for it and refuses one that names it (§13, question 10 B).
- ADR 0039 §4 and §7 (placements, and where rewards enter): a new rewarded placement
  `mission_retry`, "Retry with +500 credits" on a lost mission's result, with its pending grant in
  `AdLedger` like the start-credits bonus (§16, question 9 C).
- ADR 0044 §1: missions reuse the lesson machinery listed in §1; lessons are unchanged.
- ADR 0045 §2: a mission award (§13, question 6).
- ADR 0054 §2: two trophy kinds appended, `MISSIONS` and `STARS` (§13, question 7).
- `docs/GDD.md` "Not in version 1" and a new section "Missions"; `docs/ROADMAP.md` a new Phase 5b.

**Holds unchanged:** the sim/view split, the 15 Hz integer tick, `DetRandom` only, Commands only
for humans and AI (no new Command type), balance numbers in `data/`, ADR 0020's rule that the AI
reads the World only through `PlayerView`, ADR 0055 §11 (no map id in `game/ai`), no kernel change
(no kernel reads a mission table), the tutorial and its lessons, the skirmish flow and the
generator.

## Context
- **What a match can already do.** A `ScenarioDef` holds the map, the spawns (units and complete
  buildings for any player, neutral rows for owner 0), the rules, the factions, a `roster` of extra
  unit types and `orders` (`OrderDef`: an order at a fixed tick, turned into an ordinary Command by
  `ScenarioOrders` and recorded like a player's, ADR 0007 §9). The end of a match is one rule,
  `Outcome.run`: a player who once had a producer and has none left is defeated; the last one
  standing wins.
- **Carriers (ADR 0036 §8, `Carry.gd`).** A boarded squad is a passenger record (`pass_*`), not a
  row, so no kernel, grid, fog or targeting sees it. `Carry._unload` puts records back as rows with
  their own ids on a ring walk round the carrier; `Carry.perish` ejects the squads of a dying
  carrier with `type_carry_eject_percent` of their hp and kills the ones left. A row that boards is
  marked `hp` 0 and `build_left` `Carry.BOARDED` (-2), so REMOVE takes it out in the same tick with
  DIED flag 2 and `Outcome.count_losses` counts it for nobody. `Production.CANCELLED` (-1) and
  `Production.SOLD` (-3) use the same path.
- **Hidden things (ADR 0037 §8).** Enemy mines are hidden records until a detector comes near; a
  found mine stays marked per player. Missions borrow the idea for hidden objects (§7).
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
  beats; nothing in the sim knows the lesson's goals, so a replay cannot tell whether
  the lesson was won. A mission must end in the sim: "the captives reached the pick-up" or "the
  timer ran out" decides the winner, stops all Commands (`match_end_tick`) and must be the same in
  a replay, a restart and a future multiplayer game. Reinforcements, freed captives and objects that
  are picked up are not player actions either: no Command can create units or move a record.
- **Enemy behaviour today.** `OpponentAi` plays a whole base from an `OpponentDef` and an
  `AiDifficultyDef` (reaction, build tiers, `refineries_max`, `factories_max`, `defences_max`,
  wave timing and strength, all-in tick, strike use, income percent). Its home squad takes every
  own combat unit but the scout. `AiFactory` picks `TutorialAi` for a `TutorialScriptDef`.
- **Meta today.** `Progression` (`game/meta/progression_service.gd`) is the one writer of XP,
  lessons paid, the `career` section and the trophies (ADR 0054). `MatchSummary` is built from the
  last snapshot. Lessons pay `lesson_xp` once. The interstitial counts only skirmishes; lessons
  never touch ads.
- **Maps.** ADR 0055 gives two heights with cliffs and ramps, woods, houses (terrain `house`,
  blocked, not destructible), bridges and fords, validated by `MapRelief.validate`. In flight:
  P687/P687b lifted objects, P686b ramps drawn, P689b props, P691 the showcase map with
  `walls_enabled` on in the main scene, P693c/P694/P695 the generator's features and wiring. Today's
  straight rock lines and rings must not be used on a new map: once walls are on they show as the
  man-made rings Michael rejected (ADR 0055 §13).
- **Budget.** 150 units at 60 fps on the 2021 phone; no allocation in per-row loops; the sim's
  cost per tick is pinned by the perf suites.

## Decision

### 1. A mission is a scenario plus two data files
- **The sim part** is a new `MissionRulesDef` on the scenario: `ScenarioDef.mission` (null for
  every existing scenario, so nothing else changes). It holds the areas, the groups, the
  objectives, the triggers, the captive sites and the items of §3 to §8. `World.from_scenario`
  copies it into int arrays on the main thread, as it copies the type tables; nothing in the sim
  keeps the Resource (ADR 0012 §2).
- **The menu part** is a `MissionDef` (`game/meta/`, one file per mission in `data/missions/`):
  the stable `id` (a save key forever: `c1m1` to `c1m6` for Ironward, `c2m1` to `c2m6` for Facet,
  in the order of §19), the
  chapter and its place in it, the side (`fossil` or `renew`, the faction ids), the title, hook and
  briefing text keys, the scenario path, the local seat, the opponents and their levels (`AiDef`
  and `AiDifficultyDef` per seat, as `MatchSetup` takes them), the match seed, the par time for the
  third star (`par_ticks`) and the XP (question 6). A `MissionCatalog`
  (`data/missions/catalog.tres`) lists the chapters, one per side, in order.
- **Main goal kind.** A mission's main goal kind is the kind of its first PRIMARY objective (§4).
  Within a chapter no two missions share it; the catalog data test (P713) fails a chapter that
  breaks the rule.
- **Files of a mission `<id>`:** `data/missions/<id>.tres` (MissionDef),
  `data/scenarios/mission_<id>.tres` (the scenario with its `MissionRulesDef` as a sub-resource),
  `data/maps/mission_<id>.tres`, the enemy's defs in `data/missions/ai/` (data copies, no code),
  the mission-only unit types in `data/missions/units/` (captives, the holding building, an
  abandoned vehicle; listed in the scenario's `roster`, so no other scenario's `defs_hash` moves),
  the words in `data/missions/text_en.tres`, the test bot in `tests/missions/bots/<id>.tres`.
  `balance.yml` ignores `data/missions/**`, `data/maps/mission_*` and `data/scenarios/mission_*`
  (the pattern of P509 for the tutorial), so a mission edit starts no balance run.
- **What it reuses from the tutorial:** the scenario format and its fixed seed, `TutorialAi` as a
  scripted enemy, `GuideDock.place` for the objective card (§14), the words table and its
  `{type_id}` pattern (§15), the `MapPreview` of the map select, `MenuFlow`'s non-skirmish path,
  and the bot run (§17). It does not reuse the beats: a mission has no coach marks and no ring in
  version 1. The tutorial teaches the controls; a mission's first messages say what to do.

### 2. Where the script runs: a trigger table inside the sim
**Decision: the mission's rules run in `Sim.step`, as a sim module `Mission`
(`game/sim/Mission.gd`), in two steps: `Mission.run` inside the PRODUCTION phase, after
`Production.run` and before `Outcome.run`, and `Mission.remove_step` inside the REMOVE phase, for
the rules that take a row off the map (§6, §8).** Its state is in the state hash. There is no
Node-side mission director.
- **Why.** Ending the match, spawning reinforcements, freeing captives, moving an object from the
  ground to a unit, revealing the map and keeping score are game rules, like production spawning a
  unit at a rally point or a harvester driving itself. Rules belong in the sim. A replay rebuilds
  the World from the scenario path, so the same rules fire on the same ticks with nothing in the
  command log; a restart and a future multiplayer peer get the same result for free.
- **Commands stay the only way humans and AI act.** The mission is neither: it is the scenario.
  No new Command type is added and no player can send a mission action. A unit picks up an object
  or frees captives because the player sent it there with a MOVE; the rule does the rest. The
  mission never orders a unit of the local player, with two bounded exceptions that copy the rally
  point: a row the mission creates (a reinforcement, a freed captive) gets one arrival MOVE when it
  appears, and a convoy the player cannot command drives its route (§8). A
  data test checks that no ORDER action names a group of the local player.
- **Where `remove_step` sits.** In the REMOVE mark, after `Carry.perish` and before
  `world.remove_dead()`, with a second short call right after `remove_dead` for the claims of §8.
  A row the mission takes off (extracted, claimed) or a building a charge destroys therefore leaves
  in the same tick, as a boarded squad does, and no kernel ever sees a row with `hp` 0.
- **No new probe phase.** Both steps sit inside existing marks, as `Strike.run` sits inside FIRE.
  `SimProbe.Phase` and its `COUNT` are unchanged. No kernel: `Mission` is GDScript only, like
  `Outcome` and `Production`, and `test_sim_purity` covers it.
- **Cadence.** Conditions are checked every `check_period_ticks` (a field of `MissionRulesDef`,
  default 5, a data test keeps it in 1 to 15) at a fixed offset of the tick, so most ticks cost one
  comparison. Both steps use the same check ticks. Timers count in ticks and fire on the first
  check at or after their tick. The field lives in the mission data, not in `data/rules.tres`, so
  no `RULE_SCALARS` count moves and no balance run starts.
- **Order inside a check** (all ascending, no randomness): in REMOVE, extractions, then charges,
  then claim marks (§6, §8); in PRODUCTION, the one pass over the rows for areas and objects (§7,
  §10), then triggers in index order (each fires its actions in order), then objectives in index
  order, then the end test: a lose condition first, then the win. A mission end on the same tick as
  a standard defeat therefore takes precedence (`Outcome.run` returns at once when `match_end_tick`
  is set).
- **Rejected alternatives** are listed at the end: a Node-side director, the director as an AI
  seat, mission orders recorded as Commands, and script files per mission.

### 3. Areas and groups
- **An area** is a rectangle of tiles (`MissionAreaDef`: id, origin tile, size). At most 12 per
  mission. The data test keeps it inside the map and requires at least one cell a ground unit can
  reach from the local player's start (a BFS over `move_cost` for TRACKED, at test time only; FOOT
  for an area only captives or squads must reach).
- **A group** is a named set of rows (`MissionGroupDef`: id, owner, flags). Rows join a group in
  three ways: a scenario spawn names it (`SpawnDef.group: StringName`, new, empty by default, so no
  shipped spawn changes), a SPAWN action of §5 creates them, or a captive site of §6 seeds them. At
  load, `WorldLoad` writes the ids into the member table; ids are monotonic and never reused, and a
  captive keeps its id when it leaves a building, so an id is the member's handle for the whole
  match. The member table is ascending by id (spawns and seeds take ids in order), so a lookup is a
  binary search. At most 16 groups and 64 member ids per mission; the table is sized at load from
  the data (the spawns' and sites' counts), never resized in a tick.
- **A member state** per member id (hashed): `LIVE` (a row, a held record or dead; which one is
  read from the World), `EXTRACTED` or `CLAIMED`. Death needs no state: a member that is neither a
  row nor a record is dead.
- **Group flags:** `AI_KEEP` (the enemy's `OpponentAi` never takes the group's rows into its
  squads: guards stay at their post, §11) and `LOCKED` (a convoy the player cannot command, §8,
  Ford Run).
- A **named target** ("destroy the Deep Bore") is a group of one building. An **escort** ("the
  three tankers") is a group of units. **Captives** are a group of a captive site (§6).

### 4. Objectives (all data, `MissionObjectiveDef`)
Each objective has an id, a text key, a **role** (`PRIMARY`, `BONUS` or `FAIL`), a kind with its
parameters, and `starts_hidden` (true: a trigger activates it). Its hashed state is one of HIDDEN,
ACTIVE, DONE or FAILED plus one progress int. The kinds (the first ten from revision 1, six new):

| Kind | Parameters | DONE when | Use |
| --- | --- | --- | --- |
| `DESTROY_ALL` | owner, buildings only (bool), area (optional) | no row of the owner (or no building) with hp above 0 is left (in the area) | "destroy every Facet building" |
| `DESTROY_GROUP` | group | no member of the group is alive | a named target |
| `SURVIVE` | ticks | the tick reaches the objective's start tick + ticks | "hold out for 8 minutes" |
| `HOLD_AREA` | area, ticks, consecutive (bool) | the local player has a unit in the area and no enemy has one for `ticks` (in a row when `consecutive`; a contested check pauses, an enemy-held one resets) | capture or hold |
| `REACH_AREA` | group or type, count, area | at least `count` living members (or own rows of the type) stand in the area | escort, move there |
| `COLLECT` | credits | the player's `stat_harvested` since the start is at least `credits` | "collect 1,500 credits" |
| `BUILD` | type, count | the player owns at least `count` complete rows of the type (`build_left == 0`) | "build a Turbine Hall" |
| `KEEP_GROUP` | group, count | (a `FAIL` or `BONUS` kind) FAILED when fewer than `count` members are alive (a held captive and an extracted one count as alive, §6) | protect, "lose no tanker" |
| `TIME_LIMIT` | ticks | (a `FAIL` kind) FAILED when the tick passes start + ticks before the win | "before the Deep Bore fires" |
| `AREA_LOST` | area, ticks | (a `FAIL` kind) FAILED when an enemy holds the area for `ticks` | "do not let them take the ridge" |
| `RESCUE` | captive site, count | at least `count` of the site's captives are `EXTRACTED` (§6) | "bring three of the crew home" |
| `DELIVER` | item list, count | at least `count` of the listed items are `DELIVERED` (§7) | "bring the recorder to the Signal Mast" |
| `VISIT` | up to 8 areas, group or type (optional) | every listed area has had a qualifying own row in it at a check (progress is a bit mask) | "visit the three silent wind parks" |
| `PLANT` | target group, planter type, reach, plant ticks, count | charges have gone off on `count` members of the target group (§8) | "set charges on both pump heads" |
| `UNSEEN` | group, watcher player | (a `FAIL` or `BONUS` kind) FAILED when the watcher sees a living member of the group (§8) | "stay unseen" |
| `CLAIM` | neutral group, reach, claim ticks, count | at least `count` members of the group are `CLAIMED` by the local player (§8) | "claim the abandoned rig" |

- **Win:** every PRIMARY objective is DONE (a hidden primary must first be activated, so primaries
  can follow one another). **Lose:** any FAIL objective is FAILED, or any PRIMARY is FAILED (a
  trigger may fail one, §5). **BONUS** objectives never end the match; they count for the second
  star. The standard rule of `Outcome.run` stays on in every mission: losing your last producer
  still loses, and an enemy with no producer left is still beaten (a win even if a primary is
  open; the data test warns when a mission's primaries could be left open that way, and the
  mission's author makes the enemy's producers part of the goal or gives the enemy none).
- **A mission with no base** (a commando mission): the local player owns no producer, so the
  producer rule never ends it; the data test requires a `KEEP_GROUP` FAIL objective on the
  player's force, so it can be lost.
- **The end.** A mission win writes `winner` = the local player and `match_end_tick` = tick + 1,
  and marks the other players defeated on that tick; a loss writes the enemy (player 2) as the
  winner. From then on every Command is dropped, as today. `MatchSummary` and the result screen
  read the outcome as for a skirmish.
- **The bonuses at a win** (P892, 2026-12-14): `KEEP_GROUP` and `UNSEEN` can only fail, so as a
  BONUS they would stay ACTIVE to the end and the bonus star could never be earned. At a win (the
  end test, a trigger's END win, or `Outcome.run` making the local player the winner)
  `MissionActions.close_bonuses` checks each ACTIVE BONUS of those kinds once more on that tick and
  makes it DONE when it still holds; one that fails on that check is FAILED. A loss leaves them as
  they are. `TIME_LIMIT` and `AREA_LOST` are FAIL-only (§4 data rule), so no other bonus kind is
  left open at a win for this reason; a bonus that completes by its own rule and is not done stays
  ACTIVE (missed).
- **Every number** (ticks, counts, credits, reaches) is in the mission's `.tres` (CLAUDE.md rule
  5).

### 5. Triggers and scripted events (`MissionTriggerDef`, `MissionActionDef`)
A trigger is a condition, an optional `after` (another trigger that must have fired) with a delay
in ticks, `repeat` (0 = once; above 0 = the cooldown in ticks between firings, with a `max_fires`)
and a list of actions run in order when it fires. Conditions:
- `TICK` (at least t), `AREA_ENTERED` (at least n rows of an owner, optionally of one type, in an
  area), `GROUP_LOST` (a group has at most n members alive), `OBJECTIVE` (an objective is DONE or
  FAILED), `FLAG` (a mission flag is set), `OWN_COUNT` (a player owns at least n rows of a type).
- New: `CAPTIVES_FREED` (a site has no captive left inside, §6), `ITEM` (an item is found by the
  local player, carried or delivered, §7), `GROUP_SEEN` (a player sees a living member of a group,
  §8).

Actions:
- `SPAWN`: a list of `SpawnDef` entries (units only; no jitter, a data test enforces 0, so no
  random number is drawn) appears at an arrival tile, joins a group, and gets an **arrival order**:
  MOVE (or, for an enemy group, ATTACK_MOVE) to a tile, written the way the unit-group commands
  write an order (`order`, goal, `group_cell` -1, `Movement.reset_nav`). A full table counts
  `spawn_refused`, as production does. This is "reinforcements arrive", "an enemy attack wave" and
  "the alarm calls out the tanks".
- `ORDER`: gives a group that is not the local player's a MOVE, ATTACK_MOVE or STOP to a tile, by
  the same helper. "The bridge guards attack."
- `REVEAL`: marks an area explored for a player (the terrain and the buildings seen from then on;
  no live vision) and flags that player's fog for a full redraw, so the view picks it up through
  the snapshot's dirty lists. "A map reveal."
- `MESSAGE`: appends a message id to a ring of the last 4 (id, tick) in the hashed state. The view
  shows it (§14). The sim holds only the int; the text key is in the `MissionRulesDef` the view
  reads.
- `SET_FLAG` (one of 16 flags), `OBJECTIVE` (activate, complete or fail one), `CREDITS` (give a
  player credits), `ALLOW` (open or close a building or unit type for a player, §10), `END` (win or
  lose at once).
- New: `RELEASE` (free a site's captives now, §6: "the guards hand them over"), `ROUTE` (start a
  convoy on its waypoints, §8).
- **Determinism.** Triggers fire in index order, actions in list order; an action that cannot act
  (a dead group, a full table) does nothing and the trigger still counts as fired. No action reads
  a Resource, a clock or a random number.

### 6. Captives: find them, free them, bring them home
Michael's first named mechanic. People of the local player's side are held by the enemy at a
site; the player finds the site in the fog, frees them and leads them to a pick-up point.
- **Who they are.** A mission-only unit type per side in the scenario's `roster`
  (`data/missions/units/ironward_crew.tres`, `facet_engineers.tres`): FOOT, no weapon, slow, low
  hp, infantry armour, short sight, in no build tab. One row is drawn as two people (§18), so a
  rescue of four rows reads as eight people and costs four rows. Every number is in that data
  file.
- **Where they are held.** A `MissionCaptiveDef` (at most 4 sites per mission): the captive type,
  the count (rows), the holding building (a group of one enemy building), the guard group
  (optional), the yard area at the building's door, the muster tile, the release rules (bits
  `GUARDS` and `BREACH`), `breach_percent`, the extraction area and the captive group the ids join.
  The holding building is a mission copy of the enemy side's barracks (Bunkhouse or Crew Hall, so
  no new building art) with `type_carry_slots` of at least the count, its own
  `type_carry_eject_percent`, and no build tab, so it is not a producer and the standard rule never
  ends the match through it.
- **Held = passenger records.** At load `WorldLoad` writes one passenger record per captive
  (`pass_carrier` = the holding building's id, `pass_owner` = the local player, `pass_type` = the
  captive type, `pass_hp` = its hp, `pass_id` = a fresh id from the counter) and appends the ids to
  the captive group. Held captives are therefore records, not rows (ADR 0036 §8): no kernel, grid,
  fog or targeting sees them, so they cannot be shot, seen or ordered while inside. They count
  toward the player's unit cap, as boarded squads do (`Carry.passengers_of`), and the data test
  counts them in the unit budget and keeps `passenger_cap` above every record a mission can hold.
  Neither side can move them by Command: `apply_load` takes only an own carrier and `apply_unload`
  refuses a carrier with speed 0.
- **Freed.** On a check, in site order:
  - `GUARDS`: no member of the guard group is alive and a living row of the local player stands in
    the yard area. "Clear the guards and walk up to the door."
  - `BREACH`: the holding building's hp is at most `breach_percent` of its type's hp. "Break the
    building open." The data test keeps `breach_percent` between 10 and 90, so a hit that takes the
    building from above it to 0 at once is rare; if it happens, `Carry.perish` ejects the captives
    in REMOVE with the holding type's `type_carry_eject_percent` of their hp and kills the ones
    with no free cell, as for any carrier.
  - `RELEASE`, the action of §5, frees them whatever the rules say.
  - Freeing calls `Carry.unload_from(world, carrier_id, percent)`, the existing `_unload` ring walk
    made public (percent 100 for a free): each record becomes a row of the local player with its
    own id and an `UNLOADED` event, on a free FOOT cell up to `unload_reach_tiles` away (the data
    test checks the reach clears the holding footprint). A captive with no cell stays inside and
    comes out on the next check.
- **Then they are yours** (question 14 A). Each freed captive gets one arrival MOVE to the site's
  muster tile (the rally exception of §2), and from then on it is an ordinary unarmed row of the
  local player: the player selects it (a double-tap selects all captives of that type) and leads it
  with MOVE. A captive can board an own carrier (a Linecar or a Bunk Wagon carries FOOT), which is
  how the fast extraction of `c2m2` works. Enemies shoot captives like any infantry; the captives
  never fire.
- **Extraction.** In `remove_step`, on a check, a living captive row standing in the site's
  extraction area is extracted: `hp` 0 and `build_left` `Mission.EXTRACTED` (-4), so REMOVE takes it
  out in the same tick with DIED flag 4 (`Removal.died_flag`) and `Outcome.count_losses` counts it
  for nobody, like `Carry.BOARDED`. A captive aboard an own carrier that stands in the area is
  extracted too: its passenger record is dropped. Either way the member state becomes `EXTRACTED`.
  The view shows a lift-out at the flare (§14), never a death.
- **Fail.** A dead captive is a member that is neither a row nor a record nor `EXTRACTED`.
  `KEEP_GROUP` on the captive group counts held, free and extracted members as alive, so "lose no
  more than one of the crew" is one FAIL objective. The pass over the passenger table is bounded by
  `passenger_cap` and runs only while such an objective is active.
- **Hashed state:** the passenger records (already hashed in `passengers`), the member states, and
  per site its freed tick. Definitions in `MISSION_DEF_ARRAYS`.

### 7. Items: find something on the map and bring it home
Michael's second named mechanic. An object lies hidden in the fog, in woods or in a house; a unit
that comes near finds it, picks it up and carries it to an area.
- **Definition** (`MissionItemDef`, at most 8 per mission): id, look key (`recorder`, `crate`,
  `core`; the view's art, §18), the cell it lies on, `find_reach` and `pick_reach` (milli-tiles),
  `carrier_classes` (move class bits; FOOT, WHEELED and TRACKED by default, never AIR),
  `takers` (player bits; in version 1 the local player only, a data test), the delivery area, and
  `starts_found` (a crate dropped in the open is found from the start).
- **Hiding places.** On a woods cell (squads walk onto it, vehicles go round); on a `house` cell
  (blocked; the reaches count from the cell centre, and the data test keeps `pick_reach` at least
  1,500 so a unit beside the house can take it); or anywhere in the fog. Woods do not block sight
  (ADR 0055 question 6 A): the item is hidden because it is drawn only once found, not because the
  woods hide it.
- **State** (hashed, `item_*` arrays): `item_state` (LYING, CARRIED or DELIVERED), `item_x` and
  `item_y` (milli-tiles), `item_holder` (a row id, 0 when none) and `item_found` (a player bit
  mask).
- **Found.** On a check, a LYING item is found by a player when a living row of that player stands
  within `find_reach` (squared distance, integers). The bit stays set. Only a found item is drawn
  for that player, as a found mine stays marked (ADR 0037 §8); an unfound item is in no snapshot
  list. The `ITEM` condition fires on the local player's find ("Ferrow: that's the recorder. Get
  it out of there."), which is how a chase starts.
- **Picked up.** On a check, a LYING item that a taker has found is picked up by the lowest-id
  living, complete mobile row of that taker whose move class is in `carrier_classes`, that holds no
  item, and that stands within `pick_reach`. **One item per unit**: a row that is the holder of any
  item is skipped (at most 8 comparisons). Nothing slows the holder (a speed change would touch
  INTEGRATE's kernel).
- **Carried.** While CARRIED, each check copies the holder's position into `item_x`, `item_y`.
- **Dropped.** When the holder is gone (killed, or boarded a carrier: it is no longer a row), the
  item is LYING again at its last copied position, at most `check_period_ticks` of travel behind
  the holder's last spot; the found bits stay, so the player sees where it fell. Any eligible unit
  picks it up again by the same rule. A holder's position is always passable for its class, so the
  spot is reachable.
- **Delivered.** A CARRIED item whose holder stands in the delivery area at a check is DELIVERED
  (holder 0); it leaves the map. `DELIVER` counts delivered items.
- **Events:** a new event kind `ITEM` (9: item index, new state, x, y, holder) on found, picked
  up, dropped and delivered, for the view and the sounds; events are not hashed.
- **Where it runs:** in `Mission.run`'s one pass over the rows (§10), after REMOVE, so a holder
  killed this tick is already gone.
- **The item's place** is fixed in the data (question 15 A). Option B draws it per try from two or
  three marked cells with a mission stream (`DetRandom`, created by the `DetRng` factory beside the
  match stream and hashed with it) and a per-try seed.

### 8. Scouting, sabotage, staying unseen, claiming, and the convoy
The other kinds this ADR adds, each with its cost. Each is worth it because it gives a mission a
different main goal at a small sim cost and reuses the area pass, the member table or the removal
marks.
- **Scout several points: `VISIT`** (cost: about 40 lines, no new state beyond the progress int).
  Each listed area sets its bit when a qualifying own row is in it at a check; DONE at all bits.
  A trigger on each area (`AREA_ENTERED`) can reveal or message. It makes a mission about the map
  and the fog rather than about fighting, which suits Facet's fast scouts.
- **Sabotage: `PLANT`** (cost: about 90 lines; one progress int per target, at most 4 targets).
  In `remove_step`, on a check, a target member counts up while a living row of the planter type
  of the local player stands within `reach` of its footprint (the squared distance to the
  footprint rectangle, integers) and resets when none does. At `plant_ticks` the charge goes off:
  the target loses `charge_damage` hp (data) at once, in REMOVE, so a target it destroys dies in the
  same tick as an ordinary death (it counts as the owner's loss and collapses as usual). `PLANT`
  counts charges, not deaths: a target destroyed by fire first counts nothing, so the mission's
  force decides whether charges are the only way (a commando of rifle squads).
- **Stay unseen: `GROUP_SEEN` and `UNSEEN`** (cost: about 60 lines, no new state). On a check, a
  living member of the group is seen by the watcher when the watcher's `fog.visible` count at the
  member's cell is above 0, the `Targeting.sees` rule; at most 64 members. Fog updates one player
  per tick, so "seen" lags at most `fog_period_ticks`, the same for everyone and in every replay.
  `UNSEEN` is a FAIL or BONUS objective; `GROUP_SEEN` is the alarm trigger (SPAWN the patrol).
  The view helps the player read it (§14: watch rings).
- **Claim an abandoned vehicle: `CLAIM`** (cost: about 250 lines, row P724). Only neutral rows
  (owner 0) of mobile types in a group. In `remove_step`, on a check, a member counts up while a
  living row of the local player stands within `reach` and no row of any other player does (a
  contested check resets it). At `claim_ticks` the neutral row is marked `hp` 0 and `build_left`
  `Mission.CLAIMED` (-5), with DIED flag 5 and no loss; its type, hp and position go into the
  scratch `claim_*` arrays (empty between ticks, so not state), and right after `remove_dead` it is
  inserted again with the same id as a row of the local player (`World.insert_row`, as `Carry`
  does), order IDLE. Its fog sight starts at its player's next update and the derived lists rebuild
  on `rows_version`, as for an unloaded squad. The member state becomes `CLAIMED`.
- **Convoy: `ROUTE` and `LOCKED`** (cost: about 250 lines, row P725; Ford Run, question 13 B). A
  `LOCKED` group of the local player is a convoy the player cannot command: `Sim._apply` drops the
  ids of locked rows from a Command's `unit_ids` before it is applied (a binary search per id, at
  event cadence) and drops a Command left with none, counted. `ROUTE` gives it up to 8 waypoint
  tiles: on a check, when the lowest-id living member is within `waypoint_reach` of its waypoint,
  every living member gets a MOVE to the next one (the order helper of §5); with `halt_reach` set,
  the convoy STOPs while an enemy row is that close to the lead and goes on when none is. The
  snapshot lists the locked ids, and the view never selects them. Like a harvester's own loop, it
  is a rule driving a unit, and the player's acts stay Commands.
- **Not added** (see the alternatives): capturing an enemy player's vehicle or building, recovering
  a downed aircraft as a flying unit, and a hero unit with abilities. A downed aircraft becomes an
  item instead (its flight recorder, `c1m5`), and a commando mission is a style, not a kind: a
  mission with no base and a `KEEP_GROUP` on the force (§4).

### 9. Hashes, formats and goldens
- **Hashed state** (`MISSION_ARRAYS`, its own section `mission`, `HASH_OTHER_SECTIONS` 10): the
  objective states and progress, the trigger fire counts and last ticks, the flags, the group
  member ids and member states, the message ring, the per-player allowed types (§10), the
  objectives' start ticks, the captive sites' freed ticks, the `item_*` arrays, the plant and claim
  progress, and the convoys' waypoint indexes.
- **Definitions** (`MISSION_DEF_ARRAYS`): the copied areas, groups, objectives, triggers, actions,
  sites, items and routes, fed into `defs_hash` with the type tables. A replay of another mission
  version is refused by the existing `defs_hash` check.
- **Derived** (`UNHASHED`): the per-check area counts, rebuilt each check from the rows. The
  scratch `claim_*` arrays are empty between ticks and listed with the scratch arrays.
- **`STATE_FORMAT` 9, one re-pin under named exception 29** (P701). A new section changes the hash
  of every World, also one without a mission, so every golden moves once with no run or rule
  change: `golden_hex`, `bases_golden_hex` and the frozen-scenario and replay hashes, the same list
  as P681's exception 27. **P701 declares every hashed and definition array of §3 to §8 at size 0**
  (the captive, item, plant, claim and route arrays too), so the mechanic rows P720-P725 fill
  arrays that already exist and move no golden and no `defs_hash` of a World without a mission.
  Feeding the section only when a mission exists would keep the goldens but is a special case in
  the hash walk; ADR 0055 §15 rejected the same idea. Exception 28 stays P692's (ADR 0055);
  whichever of P692 and P701 merges second re-pins on top of the first. Next free after this ADR:
  30.
- The coverage test fails on an unlisted array, so every new array is in exactly one list.
- **No new `World.Stat`.** A stat would move `STAT_COUNT` in `native/sim_kernels/bind/
  world_access.h` and make the row a native one. The mission's cost is pinned by a bound test
  instead (§10).
- **Removal marks and events** (P724c appends the event kind `CLAIMED` (12) after these):
  `Mission.EXTRACTED` (-4) and `Mission.CLAIMED` (-5) join
  `Production.CANCELLED`, `Carry.BOARDED` and `Production.SOLD` in `Removal.died_flag` (flags 4 and
  5) and in `Outcome.count_losses`'s skip list; the event kind `ITEM` (9) is appended. None of them
  is hashed or read by a kernel.

### 10. Cost, build limits and the budget
- **Per check, `Mission.run`:** one pass over the rows if any active condition or objective names
  an area or an item can be found or picked up (rows x (areas + items), at most 150 x 20
  comparisons, on aliased arrays, no allocation), plus at most 16 groups x their ids looked up by
  id, plus the `UNSEEN` members (at most 64 fog reads).
- **Per check, `remove_step`:** the captive members against their extraction areas (at most 64),
  the plant targets and the claim members against the rows (at most (4 + 8) x 150).
- **Every other tick:** one comparison per step. Allocation only at event cadence: a SPAWN's rows
  and group ids (the group table is pre-sized), a freed captive's row, a claim's insert, a REVEAL's
  dirty mark, an `ITEM` event.
- **Units:** a data test keeps the scenario's spawns plus every SPAWN action's units plus the
  captives under 110 rows per side, so production keeps room inside the 150-unit budget.
- **Build limits** (the enemy's "build limits" and a chapter's step-by-step openings): a per player
  per type byte `allowed` (hashed, all 1 without a mission), set from `MissionRulesDef.forbidden`
  at load and changed by `ALLOW`. `Production.apply_queue` and `apply_place` refuse a forbidden
  type (dropped and counted, like any refused Command). `PlayerView` exposes the player's own
  allowed types, so the AI never sends a refused QUEUE. The build drawer shows a forbidden card
  locked, with the word LOCKED, never colour alone.

### 11. The enemy
- **The existing controllers, set up per mission, no map-specific code** (ADR 0055 §11 holds; a
  grep test asserts no mission or map id in `game/ai`):
  - `OpponentAi` with a mission's own `AiDifficultyDef` copy (reaction, waves, all-in tick,
    `factories_max`, `defences_max`, `refineries_max`, strike use, income) and its `OpponentDef`;
    its starting base is the scenario's spawns.
  - `TutorialAi` for scripted enemies with no economy (patrols, a guard group that waits).
  - The scripted waves, ambushes and alarms are the sim's `SPAWN` and `ORDER` actions (§5).
- **Changes in `game/ai` (P706, small):**
  - `PlayerView` shows the public mission state: the flags, the objectives' states and the areas
    (the player sees them on the HUD, so the AI may know them), and, for the player's own rows
    only, whether a row is in an `AI_KEEP` group or in a mission group with an arrival or `ORDER`
    order still running. It shows no item and no captive record of another player.
  - `OpponentAi` leaves `AI_KEEP` rows alone for the whole match (guards stay at the holding post)
    and other scripted rows until they are idle; then they join its home squad. So a scripted wave
    is not called home halfway.
  - `OpponentAi` never sells or mends a building that holds captives (`PlayerView` marks it), and
    skips forbidden types (§10).
  - `TutorialAi` gains a trigger `FLAG` and `OBJECTIVE` and an action `PLACE` (through
    `PlacementSpiral`, as `AiEconomy` places), appended to its enums. That serves mission enemies
    ("build a Rail Battery when the player crosses the river") and the test bot (§17).
- The enemy never picks up an item or claims a vehicle in version 1 (`takers` and `CLAIM` are the
  local player's); a race for the rig (`c2m4`) is an enemy salvage team sent by `SPAWN` with an
  `AREA_LOST` FAIL objective: "if they hold the rig for 40 seconds, they tow it away".

### 12. Maps
- **Fixed maps per mission** in `data/maps/mission_<id>.tres`, 40 x 40 to 56 x 56 (small enough
  for a phone mission of 6-15 minutes), on the standard terrain set and ADR 0055's relief where it
  helps (question 11): plateaus and ramps for a ridge to hold, a river with a bridge and a ford
  for a race, woods and houses as hiding places, cover and chokes. `MapDef.relief` on for those
  maps. No straight rock lines or rings (ADR 0055 §13); rock only as relief, water and woods as
  obstacles on flat maps.
- **Who builds them:** gameplay-dev, by hand in the `rows` and `heights` text, with a written
  workflow (`docs/MISSION_AUTHORING.md`, row P713). An optional start: a developer script freezes a
  generator map (a map code) into a `MapDef` file for hand editing (after P694); the frozen file
  no longer depends on `MapGen.VERSION`.
- **Validation:** `MapRelief.validate` and the existing map checks, plus the mission data test:
  every spawn, arrival, muster and waypoint tile passable for its move class, every area inside the
  map and reachable, every item's cell and its pick reach reachable by FOOT, groups' rows on their
  owner's side, the unit budget of §10, every text key present, no jitter, no ORDER on the local
  player's group, a `KEEP_GROUP` FAIL in a mission with no base.
- Missions are not symmetric and are not in the fairness test.

### 13. Progression, save and rewards
- **Unlock in order** (question 5): the first mission of each chapter is open from the start; each
  later one opens when the one before it in the same chapter is won. The two chapters do not wait
  on each other.
- **Stars** (question 4): 1 for the win, 1 more when every BONUS objective is DONE, 1 more for a
  win within `par_ticks` on a try without the retry bonus. Stars are worked out Node-side from the
  end snapshot (objective states and the tick) and the `MissionDef`; they are not sim state. The
  best result per mission is kept.
  (P892, 2026-12-14: a held `KEEP_GROUP` or `UNSEEN` bonus is DONE in the end snapshot, §4 "The
  bonuses at a win", so `bonus_done` and the second star read it without a meta or UI rule.)
- **Save:** a new section `missions`, owned by `Progression` through a `MissionProgress` class
  (the pattern of ADR 0054 §4): `format` 1, `stars` (mission id -> best stars 0-3), `best_ticks`
  (mission id -> fastest win), `paid` (mission ids whose first win paid), `stars_paid` (mission
  id -> stars paid) and `last_side` (the side the Missions screen opens on, question 8). Ints
  clamped on read, unknown keys carried through, no save version bump, no dates. An award writes
  `missions` and `progress` in the same frame.
- **XP** (question 6): the first win pays `mission_xp` (120) once, and each star the first time it
  is earned pays `star_xp` (30) once; a loss, a surrender or a replay of a cleared mission pays
  nothing more. Both numbers in `data/meta/progression.tres`. With 6 + 6 missions, every mission
  won with every star pays 2,520 XP in all, once. Missions do not count in the skirmish career
  (`finished`, `wins`, the wins grid).
- **Trophies** (question 7): `TrophyDef.Kind` appends `MISSIONS` (every mission of a chapter won,
  the chapter a field) and `STARS` (at least n stars in total), checked from saved state like the
  other state kinds (so they can be back-filled). Three: "The Treadline" (Ironward's chapter won),
  "Still Air" (Facet's chapter won) and "Full Marks" (all 36 stars of both chapters). No XP and no
  cosmetic (ADR 0054 §6).
- **The summary:** `MatchSummary` gains `mission_id`, the objective states, `bonus_done`, and the
  captives rescued and items delivered for the result lines; `Progression.award_match` takes the
  mission branch when `mission_id` is set.
- **Setup, restart and no resume** (question 10 B): `MatchSetup` gains `mission_id` (`VERSION` 2;
  a version-1 dictionary reads as no mission), so `MenuFlow.restart`'s round trip keeps the mission.
  A mission restart keeps the mission's own seed (a skirmish restart draws a new one), so every try
  of a mission is the same match until the player acts differently. A mission is never resumed:
  `ResumeStore.write_from` treats a setup with a `mission_id` as it treats a lesson (no file, an
  existing file deleted, `ERR_UNAVAILABLE`), and its read refuses a file that names a mission.
  Leaving a mission from the pause menu asks first ("Leave the mission? It starts over next
  time.") and ends the try with no award; the Continue item never offers a mission.
- **Start credits:** a mission never takes the menu's "+500 starting credits next match" bonus
  (`AdService.take_start_credits_bonus` is not called for it). The only extra credits a mission try
  gets are the rewarded retry's (§16), through `MatchSetup.bonus_starting_credits` and the existing
  `bonus_credits` setup array, clamped by `RulesDef.bonus_credits_max` (500), never through a
  mission rule. A try with `bonus_starting_credits` above 0 earns no third star (§13 Stars): the
  summary carries `assisted`, set from the setup.

### 14. The player's screens
- **The Missions screen** (from the main menu, question 8): two side tabs at the top, IRONWARD and
  FACET, each at least 48 dp tall with the side's mark, its word and its progress ("2/6"), opening
  on the side played last (the first time: Ironward, the tutorial's side). The tab carries the
  side's accent and its word, never colour alone. Under the tabs: the chapter's title and hook,
  then one big row per mission (at least 64 dp tall, the whole row is the button), with its number,
  title and stars. One row is marked NEXT and carries a "PLAY ›" tag: the first unwon unlocked
  mission of that chapter. A won row shows its stars as glyphs and a number ("2/3"), a locked row
  shows a lock glyph and "Win mission 2 first" in the row itself, so a tap on it explains and goes
  nowhere. One column in both orientations. No other control competes with the rows, which answers
  the Skirmish screen's "not intuitive" note.
- **The briefing** (a tap on an open row): the title, the hook and the briefing text (at most
  about 60 words), the objectives (primary first, then BONUS, each with its word), the map preview
  (today's `MapPreview` with the starts and the mission's known areas outlined; never a hidden item
  or an unfound holding site), the player's side and the enemy's, and one primary START button at
  the bottom right of the safe area (upright: full width at the bottom), plus the back link. The
  best stars and time show when the mission was won. (2026-12-01, P709: the approved placement is
  the footer bar in both orientations: START MISSION fills the bar beside the back link, the look
  Michael approved that day.)
- **The objective card in battle:** docked where the tutorial's card docks (`GuideDock.place`,
  ADR 0048 §1), so it never covers the corners. It folds to a 48 dp tab showing "1/3" (primaries
  done of all shown) and unfolds on the mission start, a new or changed objective and a message;
  it folds again after `card_fold_ms` (data, `data/missions/hud_settings.tres`) or a tap on the
  tab. Each line carries its state as a glyph and a word (DONE, FAILED, BONUS), never colour
  alone, and its progress in words ("Rescued 2 of 4", "Charges 1 of 2", "Points 2 of 3"); a timer
  reads "4:12" and its text changes only when the second does. Messages show on the card's top line,
  signed with the side's commander (§15), with the tutorial's radio chirp. The card body passes touches through (`MOUSE_FILTER_PASS`); only
  the tab takes a tap. Reduced effects: no slide, no blink. The pause menu lists all objectives.
- **Markers in the world** (fog rules hold everywhere):
  - an active objective's area is outlined on the ground and on the radar (the mission tells the
    player where);
  - a named target gets a ring only while the player sees it or remembers it (last-seen);
  - a holding building shows the captive sign (§18) once the player has seen it, and keeps it on
    its last-seen record;
  - an item is drawn only once found: lying on the ground (the last spot it fell, while not in
    sight), or as a small carried icon over its holder;
  - the extraction area shows the flare (smoke you can see from a distance and a mark on the
    radar), and an extracted captive lifts out there (DIED flag 4: no explosion, no loss sound);
  - a charge or a claim in progress shows a ring that fills round the target, in steps per check;
  - while an `UNSEEN` objective is active, every enemy row the player sees shows its sight as a
    faint watch ring (its radius is public type data), so staying unseen is a thing to read, not
    to guess;
  - a convoy shows its route as a dotted line, and its rows cannot be selected (a tap shows the
    convoy's line on the card instead).
- **The result screen** for a mission: VICTORY or DEFEAT, the objectives ticked, the stars (a new
  star marked NEW), the XP box as today, and the buttons NEXT MISSION (after a win with a next
  mission), RETRY and MISSIONS. After a loss, and only while the ad is ready, one more button: the
  rewarded "RETRY WITH +500 CREDITS" with the ad mark and the line "No third star on this try"
  (§16). Trophy lines as ADR 0054 §7.
- All of it in portrait and landscape at the six sizes of ADR 0015 §6, inside the safe areas,
  touch targets at least 48 dp.

Note (2026-12-07, NS1; ADR 0066 accepted 2026-12-07, Michael's answer 8; the text above stays as
accepted):
- **The Missions screen** opens from the main menu's PLAY level. Its mission rows are 56 dp tall,
  not "at least 64 dp". They stand in two columns sideways where the measured width holds them, and
  one column upright, so "one column in both orientations" gives way. The whole row stays the
  button.
- The chapter's hook leaves the list for the briefing's BRIEFING tab. The chapter title stays, as
  one line.
- Sideways the screen title and the two side tabs share one 48 dp row.
- A chapter that grows past what fits goes onto pages with `‹ n / N ›` (ADR 0066 §6). Row NS14.
- **The briefing** gets two tabs. MAP & GOALS holds the map, the title, the hook and the objectives.
  BRIEFING holds the sides, the commander, the briefing text and the best stars and time. START
  MISSION stays in the footer bar on both tabs (P709). A briefing text longer than its tab goes onto
  pages (ADR 0066 §9). Row NS15.
- Every screen here fits one screen with no scroll at 640x360 and 360x640 dp (ADR 0066 §1).

### 15. Words
- English text in `data/missions/text_en.tres` with the `TutorialTextDef` script (keys and words),
  registered by a `MissionText` class (the pattern of `TutorialText`): one string per key, keys
  `mission.<id>.title`, `.hook`, `.brief`, `.obj.<objective id>`, `.msg.<message id>`, and
  `mission.chapter.<n>.title` and `.hook`. A unit or building is named as `{type_id}`, so a rename
  in `data/units/` reaches the text. The menu words (button labels) use the `MenuText` pattern.
  Translations later add tables per locale, as for the tutorial.
- **Text only, no voice.** ADR 0057 (AI voice lines) covers the units' acknowledgement lines only;
  voicing mission messages or the commanders would need a new decision under a new ADR.
- **Two named commanders** (question 12 B), one per side, original characters. The messages are
  signed with the commander's name (rank, name and the side's mark, e.g. "CMDR. ADA FERROW"), not a
  "FIELD COMMAND" or "GRID CONTROL" line. The names and the persona lines live in
  `data/missions/text_en.tres` (`mission.commander.fossil.name`, `.persona`, and the same for
  `renew`), so a name Michael changes is a data edit. Proposed, for Michael to pick or change:
  - **Ironward: Commander Ada Ferrow.** A former well-head foreman who has run pump camps on the
    Treadline for twenty years. Short, dry and practical; counts every tanker and every crew member
    home.
  - **Facet: Commander Teo Saarel.** The grid engineer who designed the highland wind parks. Calm and
    exact, speaks in measurements, and is the first to worry when the ground starts to move.
- **Screening** (the architect, from what is widely known, 2026-11-29; no web search): neither name
  matches a character known from Command & Conquer or Red Alert (Kane, Tanya, Yuri, Seth, Sheppard,
  Solomon, Boyle, Granger, Kilian, Volkov and the rest of those casts), StarCraft (Raynor, Kerrigan,
  Mengsk, Swann, Stukov, Horner and others), Halo (Keyes, Johnson, Halsey, Lasky, Palmer, Locke and
  others) or Warhammer (Yarrick, Creed, Gaunt, Cain, Calgar, Thule and others), and neither is the
  name of a well-known real person. "Ferrow" and "Saarel" are made-up surnames; "Ada" and "Teo" are
  common first names. Phase 7's trademark screening checks both names with the titles; a name that
  fails there is replaced in data.
- The briefing names the commander above the briefing text; no portrait at launch (a portrait would
  be new art and its own row).

### 16. Ads (question 9 C)
- No ad on the battle screen, except the approved banner at the foot of the open pause menu.
- Leaving a finished mission's result (win or loss), the capped post-match interstitial may show
  (`MenuFlow` counts a mission as a match for the caps, as it counts a skirmish); never on the
  Missions screen, the briefing or a START. A mission left halfway is not a finished match.
- No menu start-credits bonus in a mission (it would change the stars, §13).
- The existing Double XP offer shows only when the award paid XP, so never after a loss.
- **The rewarded retry** (`mission_retry`, row P733): after a lost mission, the result screen offers
  "RETRY WITH +500 CREDITS". It follows CLAUDE.md and the `admob-policy` skill:
  - Only on explicit player choice: a button the player taps, never shown by itself, never on the
    battle screen, the pause menu, the Missions screen or the briefing.
  - At most one rewarded offer per screen: after a loss no Double XP is offered (no XP was paid), so
    the retry is that screen's only offer.
  - The offer names the exact reward and its cost ("+500 credits at the start; no third star on this
    try"). It shows only when `AdService.rewarded_ready(&"mission_retry")`; when the ad is not ready
    the button is hidden, never a spinner.
  - The reward is granted only in the SDK's reward callback, by ADR 0039 §7's path: `AdLedger`
    records one pending retry grant (the mission id and `reward_retry_credits`, 500 in
    `data/ads_settings.tres`, at most `RulesDef.bonus_credits_max`) in the `ads` save section
    before the try starts. `MenuFlow.start_mission` takes it (`AdService.take_mission_retry(id)`:
    the amount once, then 0; another mission's grant is dropped) into
    `MatchSetup.bonus_starting_credits`, so a grant survives an app kill between the ad and the
    start. A closed ad with no reward grants nothing and starts nothing.
  - The credits come only through the setup (§13), never a mission rule. That try earns no third
    star (`assisted`); the first and second stars and the XP rules are unchanged.
  - No interstitial follows the rewarded ad on the same result; the next interstitial waits for the
    caps as usual. With Remove ads the offer stays, because the player chooses it (the skill's rule).
  - Fake mode in debug builds, tests and the web preview, as every placement.

### 17. Tests (what is proven headless)
- **Sim (gdUnit4):** every objective kind and every trigger condition and action on crafted
  worlds; the order inside a check (lose before win, triggers before objectives, extractions before
  charges before claims); the cadence; a spawn into a full table; REVEAL's explored cells and dirty
  flag; build limits refused in QUEUE and PLACE; the hash coverage of every new array; a World
  without a mission unchanged in behaviour (the re-pinned goldens, no other drift); the bound test
  of §10 (no allocation per tick, comparisons per check within the bounds).
- **Captives (P720, P721):** held records are not targeted, seen or counted as rows; a LOAD or
  UNLOAD of the holding building is dropped; freed by GUARDS only with the guards dead and a row in
  the yard; freed by BREACH at the percent and not one hp above; a building destroyed in one hit
  ejects them through `perish`; a captive with no free cell comes out on the next check; the muster
  order; extraction of a row and of a record in an own carrier, same tick, DIED flag 4, no loss;
  `KEEP_GROUP` counts held, free and extracted members; `RESCUE` counts only extracted ones.
- **Items (P722):** found at `find_reach` and not one milli-tile beyond; never in the snapshot
  before found; the lowest-id eligible row picks up; a holder of one item takes no second; a row of
  a class outside `carrier_classes` never picks up; the drop at the last copied position when the
  holder dies or boards; picked up again; delivered only by a holder in the area; `ITEM` events.
- **Other kinds (P723-P725):** `VISIT` bits in any order; `PLANT` resets when the planter leaves,
  the charge in REMOVE, a destroyed target's ordinary death; `GROUP_SEEN` and `UNSEEN` against
  crafted fog counts; `CLAIM` resets when contested, re-inserts with the same id, DIED flag 5, no
  loss, fog stamped for the new owner at its next update, derived lists equal a rebuild at the
  next checkpoint; `ROUTE` waypoints, halt and go on, locked ids dropped from Commands.
- **Determinism:** each mission played twice with its bot gives equal checkpoints; `Replay.play`
  of a mission reproduces the final hash with no mission action in the log; a restart gives the
  same checkpoints as the first try for the same Commands; both sim implementations
  (`sim_impls.gd`) give the same hashes. `ResumeStore` writes no file for a mission and refuses one
  that names a mission.
- **Each mission:** a **bot clears it** (`tests/missions/test_mission_clears.gd`): the mission's
  seed, SYNC, the bot on seat 1 (a `TutorialScriptDef` in `tests/missions/bots/`, with `PLACE` from
  §11; `OpponentAi` at a fixed level for the base missions), played to the end within a tick cap;
  the winner is player 1 and every primary objective is DONE. A **loss test** per mission: a
  passive or reckless bot loses by the mission's lose condition (the timer, the lost captives, the
  lost ridge, the alarm, the towed rig or the lost base) before the cap.
- **Data:** the mission data test of §12; the catalog (ids unique, save-safe, one chapter per side,
  chapters in order, no two missions of a chapter with the same main goal kind, every mission's
  scenario, opponents and text present).
- **Ads (P733):** the retry offer only after a loss and only when the ad is ready; the grant only
  in the reward callback, saved before the start, consumed once; a closed ad grants nothing; no
  third star on that try; no interstitial after it; fake mode only in tests.
- **Meta and UI:** unlock order per chapter, stars, XP once, the save section round trip and
  carry-through; the screens at the six sizes and in both orientations; the side tabs; the card's
  dock, fold and progress words; the markers' fog rules (no unfound item or unseen holding site
  drawn); the result buttons.
- **Not in a session:** no balance run. The Actions job of the plan (P718) plays each mission's bot
  on a few seeds and reports win and length; the lead reads it.
- **Not headless:** the look and the feel (Michael's phone gate and the art look checks of §18).

### 18. Art for the new mechanics
All of it our own work under ADR 0046, with `assets/CREDITS.md` rows; no Figma AI here (units and
people come from `tools/artgen/`, ADR 0050).
- **Captive figures** (P728, art-director, `tools/artgen/`): two mission-only unit looks, Ironward
  pump crew (flare-green coveralls, an off-white band across the chest, a knit cap) and Facet line
  engineers (flare-green trousers and coat skirt under a ceramic vest, a peaked cap). No weapon, no
  helmet, no gear, hands empty and raised over the head in every frame. One row draws two people.
  Eight directions, idle and walk frames. Flare green #39BF5D, no team colour anywhere, the ground
  pad included (Michael, 2026-11-29); it sits near the extraction smoke's green on purpose.
  (Note of 2026-11-29, P728, amends ADR 0027 §4's page budget for these sheets: they carry
  `mission_only` (`ArtModel`, `IsoSheetDef`), and `IsoAtlas.build` and `planned_page` leave them
  off a page unless their `include` names the art id. `include` is empty everywhere today; the
  mission rows (P705, P709) fill it from the mission scenario. A skirmish's and the tutorial's
  pages are as before. The captives add 91 rows to the cross-faction sorted page (2847 frames).
  With main's relief band after B9 (716 rows) a mission page with the captives is 3563 rows, 21
  under 3584, at bake scale 1.0; a band at the 768-row cap would be 3615, 31 over. So a mission map
  with relief must keep captives plus its band inside 3584; the mission rows own that. A build past the budget or
  at a lowered scale reports it (`IsoAtlas.over_budget`) and clips nothing.
  `tests/view/test_mission_only_sheets.gd` pins all of this.)
  (Note of 2026-11-30, the numbers after P742 and P857; the note above stays as accepted. P742
  made the relief band lit only, at most 640 rows, and main's band is 368. On main a skirmish's
  cross-faction sorted page is 2756 rows of frames, and a mission page with the captives and
  main's band is 3215 (2847 frames + 368), 369 under 3584. P857's Spudder, once merged, makes them
  2816 frames and 3303 (2935 + 368). Captives plus a band at the 640-row cap still fit: 3487 on
  main, 3575 with the Spudder. The same test pins the current numbers.)
  (Note of 2026-11-30, P857 on top of P858's Hubcar and P656h's 440-row band; the notes above
  stay as written. With both HQ vehicles in the index a mission page with the captives and main's
  band is 3407 (2967 frames + 440), and a band at the 640-row cap would be 3607, 23 over 3584. Per
  P743's plan the real band of each kit decides, not the cap (`test_page_classes.gd`: mission room
  533 rows against the trigger of 504); the cap case is over budget and says so, clipping nothing.)
- **Objects and markers** (P729, art-director, authored SVG in `assets/art/svg/missions/`): the
  flight recorder case, a supply crate per side (a steel case in Ironward's palette, a ceramic case
  in Facet's), the carried icon, the Skyhauler wreck as a flat ground decal (debris and a broken
  tail, no height, so it needs no prop work), the extraction flare (a ground mark and four frames of
  smoke), the captive sign over a holding building, the charge and claim progress rings, the watch
  ring, and the card glyphs `glyph_captive`, `glyph_item`, `glyph_star` and `glyph_objective`.
- **Look checks for Michael** (on the phone preview, both orientations, at zoom 1.0 and the
  furthest zoom, on grass, sand and woods):
  1. Captives read at once as unarmed people of your side, not as a rifle squad, and the two sides'
     captives are told apart by shape and mark as well as colour.
  2. Nothing shows chains, cuffs, cages, bars, prison uniforms or any real-world army, police or
     aid mark (no red cross, crescent or crystal).
  3. The crates and the recorder are our own shapes in each side's palette; none looks like
     another game's pick-up crate (no wooden box with a symbol on it).
  4. The extraction flare is seen from a distance and on the radar, and is never mistaken for a
     strike marker, a mine or the rally flag.
  5. A carried object can be seen over its unit in a group of ten.
  6. The wreck reads as a downed aircraft of ours and looks like nothing from another game.

### 19. The two chapters (questions 2, 3 and 13 B)
Original stories from the GDD's factions: Ironward, an oil and gas bloc (heavy, robust, slow), and
Facet, a green-energy alliance (fast, precise, fragile). No names, plots, titles or story beats
from any other game. Rescues and hidden objects are common ideas in the genre; ours are generic and
told in our own world. The two chapters tell the same conflict over the Treadline highland from
opposite sides; neither side is the villain, and each chapter ends in its own side's victory. Six
missions a side (question 13 B).

**Chapter 1, Ironward: "The Treadline".** Commander Ada Ferrow. Hook: *A long dry season has
emptied Ironward's old wells. The deep fields lie beyond the Treadline, the worn strip of highland
where Facet has raised its wind parks. Commander Ferrow sends you to open the way.*

| # | Id | Title | Main goal kind | Hook | Goal (one line) | Teaches | Map |
| --- | --- | --- | --- | --- | --- | --- | --- |
| 1 | `c1m1` | Cold Start | `BUILD` | An abandoned Ironward pump camp at the edge of the Treadline must run again before the frost. | Build a Turbine Hall and an Oil Works, then collect 1,500 credits. Bonus: lose no unit. | building and harvesting, the objective card; a small Facet scout party at 3:00 | flat, 40 x 40, a lake and woods |
| 2 | `c1m2` | Night Crew | `RESCUE` | Facet survey teams took the camp's night crew to a holding post somewhere in the woods. | With two Rig Hands squads, a Flarejack and no base: find the post, clear its guards or break its Crew Hall open, and bring at least three of the four crew to the flare at the camp. Bonus: all four home. | searching the fog, freeing captives, leading unarmed people, a mission with no base | flat, 44 x 44, woods and a lake |
| 3 | `c1m3` | Ridge Watch | `HOLD_AREA` | Facet is moving onto the ridge above the camp; from up there they would see every move. | Take the ridge and hold it for 5 minutes against three waves. Bonus: lose no Redoubt. | high ground, holding an area, timed waves, a fail when the ridge falls | relief: a plateau with two ramps |
| 4 | `c1m4` | Ford Run | `REACH_AREA` | The camp's oil must reach the forward depot across the river, and the bridge is watched. | Three tankers drive the road by themselves and stop when attacked; clear the bridge and the ford ahead of them and get at least two to the depot. Bonus: all three arrive. | escorting a convoy you cannot steer, clearing a road, an ambush | relief: a river, a bridge, a ford, woods |
| 5 | `c1m5` | Black Box | `DELIVER` | An Ironward Skyhauler came down in the Facet hills; its flight recorder holds the only chart of the deep fields. | Find the recorder in the hamlet beyond the wreck and bring it to your Signal Mast; Facet hunters come for whoever carries it. Bonus: lose none of your search party (2026-12-02, P716: no objective kind counts a drop; the lead chose a KEEP_GROUP bonus over a sim change). | finding a hidden object, carrying it, dropping and taking it up again, a chase | relief: woods, a hamlet of houses on a plateau, the wreck |
| 6 | `c1m6` | The Treadline | `DESTROY_ALL` | Facet's forward base guards the deep fields; Ferrow wants the line held for good. | Destroy every Facet building. Bonus: your Rigworks is never destroyed. | the whole game against a full enemy base | relief: 56 x 56, plateaus, a river, woods, houses |

**Chapter 2, Facet: "Still Air".** Commander Teo Saarel. Hook: *One night the wind parks on the
Treadline stopped turning, and the Grid Hub cannot say why. Commander Saarel sends you up the
highland to find the cause before Ironward's drills reach the deep fields.*

| # | Id | Title | Main goal kind | Hook | Goal (one line) | Teaches | Map |
| --- | --- | --- | --- | --- | --- | --- | --- |
| 1 | `c2m1` | Silent Parks | `VISIT` | Three wind parks on the ridge went quiet in one night. | Drive your Swifts to the three silent parks (each visit reveals its valley: cracked footings and Ironward survey stakes), then build a Relay Post to watch the ridge. Bonus: lose no Swift. | Facet's buildings and fast scouts, scouting several points, map reveals | flat, 44 x 44, lakes and woods |
| 2 | `c2m2` | Open the Yard | `RESCUE` | Ironward took three line engineers who know the fault lines of the Treadline, to guide their bore. | Break open the Bunkhouse at the Ironward outpost before their column arrives in 7 minutes, and get at least two engineers to the pick-up at the map edge; a Linecar carries them faster. Bonus: all three out. | breaching a building, a timer, carrying people in a Linecar | flat, 48 x 48, an outpost by a lake |
| 3 | `c2m3` | Glass Farm | `SURVIVE` | Ironward tanks are coming for the valley's wind parks while the Motor Hall is still being rebuilt. | Keep at least four of the six Wind Parks standing for 8 minutes; the Motor Hall opens at 4:00. Bonus: lose no Wind Park. | defending with what you have, build limits that open during the mission | flat, 44 x 44, a valley with a lake |
| 4 | `c2m4` | Salvage | `CLAIM` | Ironward left a test bore rig in the woods when the ground gave way under it. | Find the rig and claim it before their salvage team reaches it, then drive it to your Motor Hall. Bonus: destroy the salvage team's Bunk Wagon. | claiming an abandoned vehicle, a race, a fail when the enemy holds the rig | relief: woods, a ridge with a ramp, a ford |
| 5 | `c2m5` | Quiet Charge | `PLANT` | The rig's logs point to two pump heads that feed the Deep Bore. | With Linemen and Menders and no base, slip past the Redoubts, set charges on both pump heads and get out; if a Signal Mast sees you, the alarm calls out the Bullheads. Bonus: never seen. | sight and stealth, planting charges, a mission with no base | relief: woods corridors, houses, a plateau outpost |
| 6 | `c2m6` | Still Air | `DESTROY_GROUP` | The Deep Bore at the heart of the Treadline is charging; when it fires, the highland splits. | Destroy the Deep Bore within 12 minutes. Bonus: destroy every Signal Mast. | a race against a superweapon, choosing one target inside a full base | relief: 56 x 56, plateaus, a river, woods |

**Different, not mirrored.** Both chapters rescue someone, but in opposite shapes: Ironward's is a
search with a small force and no base, freed by clearing the guards, walked home; Facet's is an
assault on an outpost under a timer, freed by breaching, carried out in a Linecar. The find
missions differ too: Ironward carries an object home through a chase, Facet claims a vehicle in a
race. Ironward guards a convoy on the move; Facet holds a valley in place. Every main goal is used
once in the two chapters but `RESCUE`.

Par times (the third star) are set from the Actions job's bot lengths in the content rows, rounded
up, in data. All titles, chapter names and the two commanders' names go on Phase 7's trademark
screening list with the other names.

### 20. Scope and launch cost (question 13 B)
Michael chose 6 + 6 against the architect's recommendation of 5 + 5 (revision 2). The fixed part:
the sim rows P701-P706 and P720-P725, the meta and screen rows P707-P712 and P733, the view and art
rows P726-P729, the kit, proof and CI rows P713, P717 and P718. The content: one hand-built map,
scenario, words, bot and loss test per mission, two missions per content row, three rows per
chapter.

| | Revision 1 | 6 + 6 (decided) |
| --- | --- | --- |
| Missions | 6 | 12 (5 flat, 7 on relief) |
| Rows after P700 | 19 | 33 (P701-P733) |
| Sim rows | P701-P704 | P701-P704, P720-P725 |
| Content rows | 3 | 6 (P714-P716, P730-P732) |
| Rows on the critical path, two content lanes / one | 9 | 11 / 14 |

- The cost of the sixth mission a side is two more maps, bots and tuning loops in the last content
  rows (P715 and P731 each carry a mission that revision 2 did not have) and the convoy row P725,
  which is off the critical path (it runs beside P720 and P722).
- **Two content lanes** (one gameplay-dev and ai-dev pair per chapter) keep the critical path at 11
  rows; one lane makes it 14. Seven of the twelve maps also wait for ADR 0055's relief look gate
  (P691) and the props (P689b).

### Implementation notes (P701, 2026-11-29)
Settled while building the mission data; the sections above stand, these make them exact.
- **Three PRs, not one.** P701 came to about 920 production lines, so it is split as a stack:
  **P701a** (the six def classes, `ScenarioDef.mission`, `SpawnDef.group`, every World array and
  int, the section `mission`, `STATE_FORMAT` 10, `defs_hash`, the re-pin under exceptions 10 and 29),
  **P701b** (`MissionRules.problems` and the `balance.yml` negations) and **P701c**
  (`MissionLoad`, the copy and the group ids at load). Only P701a moves a golden.
- **Names.** Every mission member starts with `mission_`: §7's `item_*` are `mission_item_*` and
  §8's `claim_*` are `mission_claim_*`.
- **Defs are flat int records.** Each def kind is one table (`mission_areas`, `mission_groups`,
  `mission_objectives`, `mission_triggers`, `mission_actions`, `mission_spawns`), its fields named
  by an enum of `MissionLoad` (`Area`, `Group`, `Obj`, `Trig`, `Act`, `Spawn`) whose last entry
  `STRIDE` is the record size. A reference is an index into its table, -1 for none; site, item and
  route references stay -1 until P720, P722 and P725 add those defs (their tables `mission_sites`,
  `mission_items`, `mission_routes`, `mission_route_tiles` exist, empty). VISIT's areas and
  DELIVER's items sit in the flat `mission_obj_list`. Area records hold the end tile exclusive
  (x0, y0, x1, y1).
- **Def ints.** `mission_period` (the check period; 0 = no mission, so P702 needs one comparison)
  and `mission_player` (the scenario's local player, which a World did not know) are
  `MISSION_DEF_SCALARS`, fed into `defs_hash` as one block after `MISSION_DEF_ARRAYS` and repeated in
  `UNHASHED_SCALARS`, like the rule ints. Text keys (messages, objective texts) are not copied: the
  sim keeps indexes only.
- **Groups and members.** Each group owns one stretch of the member table (record: owner, flags,
  first slot, cap). The cap is its spawns' rows plus the units of every SPAWN action naming it, so
  the table never grows in a tick; the spawns' ids fill it at load in scenario order, and
  `mission_group_size` (hashed, per group) counts the filled slots, so the live part of a stretch is
  ascending and a lookup is a binary search over `first .. first + size`. P720 adds the captive
  sites' counts to the cap.
- **The message ring** is four (id, tick) slots, oldest first, id -1 empty; a MESSAGE shifts it
  (P703), so no head index is stored.
- **`mission_allowed`** is a `PackedByteArray`, entry `player * types + type`, sized and filled with
  1 in `size_match_state` for every World (a hand-built one too), and zeroed for the forbidden
  pairs at load.
- **Where the extra arrays sit.** `mission_area_count` (areas x players, rebuilt per check) is in
  `DERIVED_ARRAYS`. The claim scratch is in `RUNTIME_ARRAYS`, not `SCRATCH_ARRAYS`: it is
  variable-length and empty between ticks, like `events`, while `SCRATCH_ARRAYS` are sized to
  `max_rows` by prepare(). `MatchSnapshot.NOT_COPIED` lists every new array until P705 copies what
  the HUD reads.
- **A mission with a problem loads no mission at all** (no tables, no SPAWN types), as a map that
  fails `validate()` loads as open grass. `MissionRules.problems` holds every rule that needs no
  path search and no text table; the reachability and text checks of §12 stay with the mission
  data test (P713). Beyond §12 it also checks that a spawn's group has the spawn's owner, that a
  SPAWN's arrival order is MOVE or ATTACK_MOVE, and that an ORDER gives STOP, MOVE or ATTACK_MOVE.
- **`STATE_FORMAT` 10, not 9.** P791 (#817, ADR 0060 section 2) merged first and took 9 for the
  drive-out's row columns, so P701 is 10 (lead, 2026-11-30); §3 and §9's "9" read 10.
- **Re-pin (exceptions 10 and 29).** Every section but the header and `mission` equals `origin/main`
  at 7e9afeba on seven scenarios after 600 ticks (`tests/sim/mission/test_mission_no_drift.gd`).
  Moved: `TICK_0_SEED_1`, `perf_gate.tres` `golden_hex`, `bases_golden_hex`, `air_golden_hex`,
  `test_blackout_rule_zero_hash` `MAIN_HASH`, `test_guide_view_only`'s landscape and portrait
  hashes (ticks and command words unchanged). The sanitizer reader knows format 10 (no kernel reads
  the section).

### Implementation notes (P707, 2026-11-29)
Row P707 (mission meta), monetization-dev, branch `claude/p707-mission-meta`.
- **Classes** in `game/meta/`: `MissionDef` (id, chapter, place, side, scenario path, seat,
  opponents and levels, seed, `par_ticks`; `stars_for(summary)`; `text_key(part)` builds
  `mission.<id>.<part>`, so the keys are not stored), `MissionChapterDef` (number, side, missions;
  `title_key()` and `hook_key()`), `MissionCatalog` (`find`, `chapter`, `chapter_for_side`,
  `previous`, `next` for P708's next-mission seam, `mission_ids`, `problem`), `MissionProgress`
  (the `missions` section, `format` 1) and `MissionBook`.
- **`MissionBook`** is new: `Progression` already had the 20 public methods gdlint allows, so the
  read side (stars, best time, won, unlocked, last side) and the one setter (`set_last_side`) live
  on `Progression.missions`, a `MissionBook` made in `bind`. `bind` takes the catalog as a fourth
  argument (`mission_catalog`; null loads `data/missions/catalog.tres`). The award stays in
  `award_match`.
- **XP lives in `ProgressionDef` only** (`mission_xp` 120, `star_xp` 30), not in `MissionDef`
  (§1 lists "the XP"): one number for every mission, as question 6 set it. Stars are counted, not
  named: `stars_paid` is the highest count paid, so a 3-star first win pays 120 + 90 and a later
  try pays only for a count above it.
- **The award:** a loss, a draw, a surrender or an abandoned try returns null and writes nothing
  (as an unwon lesson). A win returns an `XpAward` with `stars` and `new_stars` (above the best
  before, for the result's NEW). A win that pays XP gets an id like a skirmish award, so the Double
  XP offer can apply to it; a replay with no new star is an award of 0 XP with the empty id (P712:
  show the stars, no XP box). `missions` is written before `progress`; when `progress` is refused
  the old `missions` section is put back. `career` is written with the award (counters unchanged)
  so the back-fill of ADR 0054 §5 never counts a mission's award id as a skirmish. Missions never
  reach `CareerStats.record`, and a MATCH trophy is never met by a mission summary.
- **Trophies:** `TrophyDef.Kind` appends `MISSIONS` (field `chapter`) and `STARS` (field `count`).
  `TrophyRules.state_met` and `newly_earned` take the progress and the catalog as optional
  arguments (no mission trophy without them), and `refresh_trophies` back-fills them. A chapter with
  no missions is never won. `STARS` sums the best stars of the catalog's missions only. Entries
  `the_treadline` (chapter 1, glyph `emblem_fossil`), `still_air` (chapter 2, `emblem_renew`) and
  `full_marks` (36, `glyph_victory` until P729's `glyph_star`), no reward; the catalog has 19.
- **`MatchSummary`** gains `mission_id`, `objective_states`, `bonus_done`, `captives_rescued`,
  `items_delivered` and `assisted`. `from_snapshot` takes `setup_mission_id` and `setup_assisted`
  (set only with a mission id); P705 fills the other fields from the snapshot, P733 passes
  `assisted` from the setup.
- **Catalog check** (`MissionCatalog.problem`): chapters 1, 2, ... in order, one per side, each
  mission in place with the id `c<chapter>m<place>`, its chapter's side and `par_ticks` not below
  0. The main-goal-kind rule and the files a mission names stay with P713's data test.
  `data/missions/catalog.tres` holds the two chapters, empty.
- **Save:** no save version bump. A save from before missions has no section and reads as nothing
  played; a test loads such a file, awards a mission and checks `progress`, `career` and
  `tutorial` come back unchanged beside the new section.
- **Commander names approved:** Michael approved the commander names on 2026-11-29: "Commander
  Ada Ferrow" for Ironward and "Commander Teo Saarel" for Facet. They are no longer proposals: they
  replace "proposed" in §15 and in the short summary at the top. They still go on Phase 7's
  trademark screening list with the titles.
- **Left to other rows:** `data/missions/text_en.tres`, which will hold the two names
  (`mission.commander.<side>.name`), belongs to P713 (the plan's shared-files list); the `balance.yml` negation for `data/missions/**` is P701's
  (pinned by `test_ci_balance_workflow.gd`), so until it lands a push that touches
  `data/missions/` starts a balance run.

### Implementation notes (P708, 2026-11-29)
- **MatchSetup and resume (P708, not P705; lead, 2026-11-29).** `MatchSetup.mission_id` and
  `VERSION` 2 landed with the Missions screen, because `start_mission` needs them: a version-1
  dictionary reads as no mission, a version-2 one must carry the key. `MatchSetup.restarts_only()`
  (a lesson or a mission) is what `ResumeStore` refuses and what keeps a seed on a restart. P705
  builds its snapshot and summary work on this, and P695 takes the version after P705.
- **MenuFlow.** `start_mission(def)` builds the setup from the `MissionDef` (`mission_setup`) and
  goes through `start_match`: the mission's fixed seed, no menu start-credits bonus (the grant
  waits for the next skirmish), counted for the ad caps and followed by the post-match
  interstitial as a skirmish is (§16). `restart()` keeps a mission's seed. `next_mission()` is
  P712's seam: the next mission of the chapter after a won mission, when it is open. The flow got
  a `progression` seam (null: the autoload) so the suites score against their own save.
- **MissionText and `data/missions/text_en.tres`** were started here (lead, 2026-11-29; P713
  extends them): the chapter titles and hooks, the twelve mission titles of §19 and the two
  commanders. Michael approved both chapter hooks exactly as written on 2026-11-29: "Ironward's
  old wells have run dry. The deep fields lie beyond the Treadline, where Facet's wind parks stand.
  Open the way." and "In one night the wind parks on the Treadline stopped turning. Find out why
  before Ironward's drills reach the deep fields."
- **MISSIONS stays hidden** on the main menu while no chapter has a mission (lead, 2026-11-29), so
  the shipped game never opens an empty screen before P714; its help row is
  `later-missions-screen` under "Not yet in the game" until then.
- **The screen as built.** The tabs are `MenuTab` / `MenuTabOn` toggle buttons with the side's
  emblem and two lines, the word and the progress, so a narrow phone never cuts the progress. A
  row is a `MenuMapCard` (`On` for NEXT, `Locked`) holding a flat button over the whole row; the
  number, the counts and the tags never wrap. Until P709 a tap on an open row starts the mission
  (`open_mission`, the briefing's seam). The stars use `glyph_star.svg` (P729).
- **Approved.** Michael approved the Missions screen as shown in the proof shots (branch
  `claude/p708-proof`, fixture catalog, landscape and portrait at device scale 2) on 2026-11-29.

### Implementation notes (P702, 2026-11-30)
`Mission.run` and `Mission.check` (`game/sim/Mission.gd`), stacked on P701c (it reads the tables
`MissionLoad` fills). Settled while building it; §2 and §4 stand, these make them exact.
- **Cadence.** A check runs on every tick that is a multiple of `check_period_ticks`, tick 0
  included (the "fixed offset" of §2 is 0). Without a mission and after the end, `run` is one
  comparison.
- **The row pass** runs only when an active objective needs it: HOLD_AREA and AREA_LOST read
  `mission_area_count` (the units of each player per area), and the counting kinds (DESTROY_ALL,
  BUILD, REACH_AREA by type) are counted straight into their progress. A **unit** is a row whose
  type has no footprint; an **enemy** is any player but the local one and neutral 0. Area tests
  use milli-tiles against the area's tile bounds, the end exclusive.
- **Progress per kind** (what P705's HUD reads): the rows left (DESTROY_ALL), the members alive
  (DESTROY_GROUP, KEEP_GROUP), the ticks since the start, capped at `ticks` (SURVIVE,
  TIME_LIMIT), the ticks held (HOLD_AREA, AREA_LOST), the rows in the area (REACH_AREA), the
  credits harvested since the start (COLLECT) and the complete rows (BUILD).
- **COLLECT's start** is the local player's `stat_harvested` total when it becomes active, kept in
  `mission_obj_start` (the start tick for every other kind), so no array is added.
- **HOLD_AREA and AREA_LOST.** A held check adds `check_period_ticks`. With `consecutive`,
  HOLD_AREA pauses on a contested check and goes back to 0 on any other one (the enemy's alone or
  nobody's). Without it, only the held checks count. AREA_LOST always counts in a row.
- **Alive:** a member that is EXTRACTED, or CLAIMED or LIVE with a row whose hp is above 0
  (CLAIMED by its row since P724b). REACH_AREA by group counts only LIVE and CLAIMED rows in the
  area.
- **The end.** A loss makes player 2 the winner, or player 1 when the local player is 2. A win
  marks every other player still playing defeated on the same stamp.
- **`Mission.activate`** is the seam for P703's OBJECTIVE action: HIDDEN becomes ACTIVE from that
  tick, with progress 0.
- **The bound seam** is `Mission.check`'s return value: the comparisons over rows and members (one
  per row and area, one per row and counting objective, one per filled member slot), no
  `World.Stat`.
- **No golden moves:** no golden scenario has a mission, and Mission.run without one is one
  comparison (`test_mission_no_drift` stays green).

### Implementation notes (P703, 2026-11-30)
`MissionTriggers` (conditions and firing) and `MissionActions` (`game/sim/`), called from
`Mission.check` between the row pass and the objectives; stacked on P702. All of revision 1's
actions fit in one row (about 340 production lines), so no P703b.
- **When a trigger may fire:** fewer than `max_fires` fires (only one when `repeat` is 0, whatever
  `max_fires` says); at least `repeat` ticks since its last fire; its `after` trigger has fired;
  and the tick is at least that fire + `delay_ticks` (with no `after`, at least `delay_ticks`).
  Triggers go in index order, so one fire can let a later trigger fire on the same check.
- **Conditions.** AREA_ENTERED counts units (rows with no footprint): without a type it reads
  `mission_area_count`, and such a trigger makes the row pass run; with a type it counts the rows
  itself. OWN_COUNT counts complete rows (`build_left` 0). GROUP_LOST uses
  `Mission.alive_members`. CAPTIVES_FREED, ITEM and GROUP_SEEN never hold until their rows.
- **SPAWN** places each block from the arrival tile in `columns` and `spacing`, the group's owner
  owns the units, and they take the group's next member slots. A unit with no slot left counts
  `spawn_refused` and is not added. The new rows get the arrival order through
  `MissionActions.point_order`, which writes MOVE, ATTACK_MOVE and STOP as Sim's Commands do
  (Formation, `reset_nav`, Harvest and Carry release). ORDER uses the same writer for the group's
  living LIVE rows, and never for a group of the local player.
- **REVEAL** sets the area's `explored` cells for the player and flags its block as overflowed
  (`dirty_full`) with a version step, so the view redraws it in full.
- **MESSAGE** writes the first empty slot of the ring, or shifts the oldest out. OBJECTIVE never
  changes a DONE or FAILED objective. CREDITS never take a player below 0. ALLOW writes 1 or 0.
  END ends the match at once: the rest of the trigger's actions, the later triggers, the
  objectives and the end test are skipped on that check.
- **The cost seam** adds the triggers' row counts (one per row for a typed AREA_ENTERED or an
  OWN_COUNT that may fire) and member lookups to `Mission.check`'s return.
- **No golden moves.**

### Implementation notes (P705, 2026-11-30)
Stacked on P702. P708 had already added `MatchSetup.mission_id`, the version bump and
`ResumeStore`'s refusal, and P695b has since taken `MatchSetup` `VERSION` 3, so P705 adds no
version.
- **The snapshot** copies, under their World names: `mission_areas` and `mission_objectives` (the
  def records, static in a match, for the markers and the card's words), `mission_obj_state`,
  `mission_obj_progress` and `mission_obj_start` (the card and its timer), `mission_msg_id` and
  `mission_msg_tick` (the message line), and `mission_allowed` (the build drawer's LOCKED card,
  P711). It also copies the scalars `mission_period` (0: no mission) and `mission_player`. The
  captives', items' and other mechanics' arrays stayed in `NOT_COPIED` until P726. Every field
  goes through the one `capture()`, so SYNC and WORKER agree; the WORKER lockstep compares every
  copied field.
- **`MatchSummary.from_snapshot`**, for a mission only, copies `objective_states`. `bonus_done` is
  true when the mission has at least one BONUS and all of them are DONE: a mission with no BONUS
  gets no second star. `captives_rescued` and `items_delivered` stay 0 until P720 and P722.
- **Resume:** a file that names a mission is refused on read and deleted (a new test; the write
  refusal was P708's).

### Implementation notes (P706, 2026-11-30)
No sim change; skirmish behaviour does not move (test_ai_determinism, test_smoke_run,
test_demo_golden and test_golden_hashes unchanged).
- **PlayerView:** `mission_flags`, `mission_obj_state` and `mission_areas` (copies, empty without
  a mission) and `own_mission(id)`: MISSION_MEMBER, plus MISSION_KEEP for an AI_KEEP group, for a
  LIVE member of the viewer's own mission groups only. No other player's group, member, captive
  record or item is copied. **P706b** (after P720): `MISSION_HOLDING` marks the viewer's own
  building of a captive site, and `AiEconomy`'s mend census never takes it (the AI never sells).
- **The squad intake** (`AiIntel.refresh`, the list `AiArmy` builds its squads from): an AI_KEEP
  member never joins; another member of the player's mission groups is left out while its scripted
  order runs and joins from the first think that sees it IDLE, for good (`_released`). Think and
  slot code are untouched.
- **The economy:** `AiEconomy` passes over a forbidden step of its build order and a forbidden
  type of its loop or power swap, and `_buildable` (the tanker's path), `AiProduction._queueable`
  and `TutorialAi._can_queue` refuse a forbidden type, so no QUEUE is sent and none is dropped.
  The requirements still hold: a side forbidden its power plant cannot build what needs one.
- **TutorialAi:** triggers FLAG (`threshold` = the flag) and OBJECTIVE (`threshold` = the
  objective, `trigger_state` its state) and the action PLACE (the ready head of `action_type` on
  the first placement spiral slot round the target that the view accepts), appended to the enums;
  its orders leave AI_KEEP rows alone.
- **The grep test** (`test_ai_no_map_ids`) also fails on a `c<n>m<n>` word or a catalog mission's
  id in `game/ai`.

### Implementation notes (P711, 2026-11-30)
P711 is split in two. **P711a** hides the build drawer's cards of forbidden types (touch-ux;
Michael 2026-11-30, option a). **P711b** is `MissionMarkers` and the radar's outlines.
- **Hidden cards (P711a).** `BuildSidebar` reads the snapshot's `mission_allowed`. A type the
  mission forbids the local player has no card in the drawer, and the open tab is laid out again so
  the grid closes up with no gap; a tab whose every card is forbidden stays, with its empty grid.
  An ALLOW brings the card back in its place.
- **Outlines (P711b).** Every area an ACTIVE objective names (`Obj.AREA`) is outlined on the ground
  at z 5. That is over the fog (4), because the mission tells the player where to go, and under
  the sorted rows (10). The line runs along the tile edges, one point per tile corner, each lifted
  by `WorldSort.relief` at that corner: a light stroke on a dark outline, in dp. It is rebuilt only
  when the objective states, the relief or the match change. **P723b:** an ACTIVE VISIT's listed
  areas that are not visited yet (bit k of its progress clear for its k-th area) are outlined too,
  on the ground and the radar; the snapshot copies `mission_obj_list` for that, and a new VISIT bit
  rebuilds the outlines (`MissionMarkers.visit_key`).
- **The target ring (P711b)** goes round each living building of an ACTIVE DESTROY_GROUP's group,
  in amber on a dark outline. It shows while the local player sees a cell of the footprint
  (`BuildingLayer.is_seen`), or at the player's last-seen record of it (`ghost_id`); a target never
  seen gets none. The snapshot now also copies `mission_groups`, `mission_group_size` and
  `mission_member_id` for it.
- **The radar (P711b).** `MinimapImage` paints the border cells of the same areas light
  (`AREA_MARK`, a hollow rectangle: a shape no row's mark has), under the rows and whatever the fog.
  The radar scope and the full map show the same picture.

### Implementation notes (P720, 2026-11-30)
`MissionCaptiveDef` (`MissionRulesDef.captives`, at most `SITES_MAX` 4) and the `MissionLoad.Site`
record in `mission_sites`; the site pass is in `Mission.check`, after the row pass and before the
triggers, so a CAPTIVES_FREED trigger sees a site freed on the same check.
- **Load:** after the groups, one passenger record per captive in the holding building (the first
  member of its group), owner the local player, the type's full hp, a fresh id from `next_id`
  (after every scenario spawn), appended to the captive group. `mission_site_freed` is sized per
  site at -1. A captive group's stretch is sized for its sites' counts.
- **Freeing:** `mission_site_freed` is stamped with the tick the first time GUARDS (no guard alive
  and a unit of the local player in the yard, from `mission_area_count`; a held GUARDS site makes
  the row pass run), BREACH (hp at most `breach_percent` of the type's max) or a RELEASE action
  holds. A freed site unloads what is still aboard on every check through the new
  `Carry.unload_from` (the `_unload` ring walk at 100 %, then `Buildings.rebuild_lists`), and the
  new rows (found by their `UNLOADED` events) get one MOVE to the muster tile through
  `MissionActions.point_order`. A captive with no cell stays and comes out on a later check, even
  if the building has been mended. A building that dies first ejects them in REMOVE through
  `Carry.perish` at its eject percent (no muster MOVE, the site's tick stays -1); LOAD and UNLOAD
  of it are refused by `Carry` as for any building (speed 0).
- **Alive:** `Mission.alive_members` counts a LIVE member with no row as alive when its id is a
  passenger record (held, or aboard a carrier): a pass over the live records, no allocation. This
  also changes P702's count for a member squad aboard an own carrier, which was counted dead.
- **Data rules** (`MissionRules`): a known captive type and a count of 1 or more; the captive
  group is the local player's; the holding group is filled by exactly one enemy building spawn of
  count 1 in no build tab, with `carry_slots` of at least the count and `2 * unload_reach_tiles`
  at least its longer side; release bits within GUARDS | BREACH and a yard for GUARDS;
  `breach_percent` 10..90 with BREACH; the muster tile inside the map; all captives within
  `passenger_cap`; a RELEASE action and a CAPTIVES_FREED trigger name a site; an objective's site
  is known. The unit budget with the captives stays the data test's (P713).
- **No native change, no golden moves, no `STATE_FORMAT` step:** `mission_site_freed` was hashed
  since P701 and is sized only in a mission world; both implementations step a release to the same
  hash.

### Implementation notes (P721, 2026-11-30)
Stacked on P720.
- **`Mission.remove_step`** runs in REMOVE, after `Carry.perish` and before `World.remove_dead`
  (the `Sim.gd` line), and only on a check tick of a world with a site before the end. For each
  site's captive group, a LIVE member is EXTRACTED when its living, complete row stands in the
  extraction area (hp 0, `build_left` `Mission.EXTRACTED` -4, so it leaves in the same REMOVE with
  DIED flag `Removal.FLAG_EXTRACTED` 4 and `Outcome.count_losses` skips it), or when its passenger
  record rides a living carrier of the local player standing in the area (the record is dropped
  through the new narrow seam `Carry.drop_extracted`; the carrier stays). A record in an enemy's
  building is never extracted. No allocation: the group's member slots, and the passenger table
  for a member with no row.
- **Order:** REMOVE comes before PRODUCTION in a step, so RESCUE sees an extraction on the same
  tick it happens.
- **RESCUE:** progress is the site's captive members that are EXTRACTED, DONE at `count`.
  MissionRules: RESCUE names a known site with `count` 1..the site's count, and a site's extraction
  area is now required.
- **The view, until P727's lift-out:** `EffectsLayer` plays no death burst for flag 4 (as for a
  boarding), and `BattleSounds` has no cue for it; both are tested.
- `Carry.unload_from` rebuilds the building lists only when `_unload` took a record out.
- **No native change, no golden moves, no `STATE_FORMAT` step;** the P701 rig (a mission with no
  site) replays to the same hash.

### Implementation notes (P722, 2026-11-30)
`MissionItemDef` (`MissionRulesDef.items`, at most `ITEMS_MAX` 8) and the `MissionLoad.Item`
record in `mission_items` (cell, find and pick reaches, carrier class bits, taker bits, delivery
area; the look key is the view's and not copied). The hashed `mission_item_*` arrays P701
declared are sized per item: LYING at the cell's centre, holder 0, found = the takers' bits when
`starts_found`. DELIVER's list entries and the ITEM trigger's item are mapped.
- **Order in a check:** the CARRIED items first (copy the holder's position; DELIVERED in the
  area, holder 0; LYING at the last copied position when the holder is no longer a row), then the
  row pass, which runs while any item is LYING (finds, and each item's pick-up candidate), then
  the pick-ups, then the triggers.
- **The pick is by id, not row index:** the candidate is the lowest `unit_id` among the eligible
  rows (living, complete, mobile, a class in `carrier_classes`, a taker, holding no item, within
  `pick_reach`). Rows are kept ascending by id (`insert_row`), so the two agree, but the rule reads
  ids. The candidate is kept as a negative id in `mission_item_holder` during the pass (no
  allocation) and picks up after it when a taker has found the item by then, so a find and a pick
  on the same check do not depend on row order. A row that became the candidate of two items takes
  the first by index; the other waits for the next check.
- **The ITEM event** is `[9, item, x, y, state, holder, found bits, 0]`: x and y at +2 and +3 as in
  every other kind (the view's readers rely on that), which reorders the list of §7. Kind 9 was
  free; every reader matches kinds by name.
- **ITEM condition:** `item_state` CARRIED or DELIVERED compares the state; `MissionItemDef.FOUND`
  (3) reads the local player's found bit. **DELIVER:** progress is the listed items DELIVERED, DONE
  at `count`.
- **Data rules:** the cell inside the map; reaches of 0 or more; carrier classes not 0 and ground
  only; takers exactly the local player (version 1); a known delivery area; at most 8; DELIVER's
  items known and `count` 1..listed; an ITEM trigger names a known item and CARRIED, DELIVERED or
  FOUND. A house cell's `pick_reach` of at least 1,500 needs the terrain and stays the mission
  data test's (P713). Not in the snapshot before it is found (P726: copied masked).
- **No native change, no golden moves, no `STATE_FORMAT` step:** the item arrays were hashed since
  P701 and are sized only in a mission world; both implementations carry an item home to the same
  hash.

### Implementation notes (P723, 2026-11-30)
`VISIT`, `PLANT`, `UNSEEN` and the `GROUP_SEEN` condition, in `Mission` and `MissionTriggers`;
§8 stands, these make it exact.
- **VISIT** reads the row pass (an ACTIVE VISIT makes it run). Bit k of the progress is the k-th
  listed area (`mission_obj_list`), not the area's index, and is set when a qualifying living row
  of the local player stands in it at a check: a LIVE member of the objective's group (a binary
  search over the group's ascending stretch, `Mission.member_slot`), else a row of its type, else
  any unit (no footprint). Bits are never cleared; DONE when all are set.
- **PLANT** runs in `Mission.charge_step` (REMOVE, on a check tick only, after `Carry.board` and
  before `Carry.perish`, so a carrier a charge destroys ejects its passengers exactly as a kill by
  fire does; extraction stays in `Mission.remove_step` after `Carry.perish`). Target k is the k-th member slot of the objective's
  group; its count is `mission_plant_progress[objective * 4 + k]`, sized objectives x
  `PLANT_TARGETS_MAX` (4) only by a mission with a PLANT, so a World without one keeps it at size 0.
  On a check it counts up by `mission_period` (capped at `ticks`) while a living, complete row of
  the local player of the planter type stands within `reach` of the target's footprint rectangle
  (squared distance, integers; a unit target is a point), and goes back to 0 when none does. When
  it reaches `ticks` the target loses `amount` hp once; a charge that destroys it is an ordinary
  death in the same REMOVE (DIED flag 0, its owner's loss as for any death); a target already at
  hp 0 takes no charge. The objective's progress is the targets whose count reached `ticks`:
  charges, not deaths, so a target destroyed by fire first counts nothing. DONE at `count`, read
  by `Mission.run` in PRODUCTION of the same tick (REMOVE comes first).
- **UNSEEN and GROUP_SEEN** share `Mission.seen`: a LIVE member with a living row is seen when the
  watcher's fog `visible` count at its cell is above 0 (`Targeting.sees`). UNSEEN's progress is 1
  once seen, FAILED then; GROUP_SEEN holds then. **Both lag the fog:** fog updates one player per
  tick, so a member that walks into sight is seen within `fog_period_ticks` plus one check period,
  the same in every run and replay. Mission authors should time an alarm with that lag in mind.
  A member aboard a carrier is no row and is never seen; the carrier is seen if it is a member.
- **Data rules:** PLANT's group has 1 to 4 members (spawns, sites and SPAWN units), its `count` is
  1 up to them, and it names a planter type, `ticks`, `amount` and `reach` above 0; UNSEEN's
  watcher and a GROUP_SEEN trigger's player are players, and GROUP_SEEN names a known group; a
  VISIT or UNSEEN group is the local player's, and a VISIT names a group or a type, not both.
- **No native change, no golden moves, no `STATE_FORMAT` step:** `mission_plant_progress` has been
  hashed since P701 and is sized only by a mission with a PLANT; VISIT and UNSEEN add no state.
- The markers for VISIT's areas (the not yet visited ones) are P723b, after P711b.

### Implementation notes (P724, 2026-12-01)
`CLAIM` in `Mission` (`_claim` in `remove_step`, `claim_insert` in `Sim.step`); §8 stands, these
make it exact.
- **The claimer is `mission_player`,** the scenario's local player copied at load (mission data),
  never a fixed player id; a test claims with player 2 as the mission's player.
- **Order in REMOVE:** `Carry.board`, `Mission.charge_step`, `Carry.perish`, `Mission.remove_step`
  (extractions, then the claim marks), `Deploy.finish`, `World.remove_dead`, then
  `Mission.claim_insert`, before `Reveal.run`.
- **Count:** target k is the k-th member slot of the objective's neutral group (at most
  `CLAIM_TARGETS_MAX` 8), a LIVE row of owner 0 with hp above 0; its count is
  `mission_claim_progress[objective * 8 + k]`, sized objectives x 8 only by a mission with a CLAIM.
  On a check (point distances, integers, `reach` from the target's position): a living row of a
  player other than the mission's in reach sets it back to 0 (contested, or the enemy alone); else
  a living row of the mission's player in reach adds `mission_period` (capped at `ticks`); nobody in
  reach pauses it. Only ground units claim or contest: neutral rows, buildings and aircraft never
  do (an enemy turret beside the rig would contest it for ever, a hovering aircraft could claim).
- **The claim** at `ticks`: the row gets hp 0 and `build_left` `Mission.CLAIMED` (-5), its id,
  type, hp and position go into the scratch `mission_claim_*` arrays, and its member state becomes
  CLAIMED (alive, §3). `remove_dead` takes it with DIED flag 5 (`Removal.FLAG_CLAIMED`); no loss
  (`Outcome.count_losses` skips CLAIMED, and a neutral row counts for nobody anyway); the view plays
  no burst for flag 5 (`EffectsLayer`; the claim change itself is P727's). `claim_insert` then
  inserts it with the same id for the mission's player (`World.insert_row`: idle, its fog stamped
  at that player's next update, the derived lists rebuilt on `rows_version` in the same tick's
  ECONOMY, so a claimed tanker is in `harvester_rows`), writes a CLAIMED event for it
  (`World.Event.CLAIMED`, 12, a SPAWNED record's layout; P724c, 2026-12-01: not a SPAWNED, so no
  unit-ready cue, voice or exit puff; events are not hashed) and empties the scratch arrays, so they are empty at every tick's end. The removal frees the row the insert
  takes, so the insert is never refused for room.
- **A CLAIMED member counts alive only while its row lives** (P724b, 2026-12-01; it changes §3's
  "alive" for CLAIMED): `alive_members` (KEEP_GROUP, DESTROY_GROUP, GROUP_LOST, REACH_AREA by
  group) and `seen` (UNSEEN, GROUP_SEEN) read the re-inserted row, as for a LIVE member, so a
  claimed vehicle that dies is lost and one driven into an area counts there. Ids are never reused
  in a match, so a removed row's id maps to no row. RESCUE, CLAIM's own count, PlayerView's
  `own_mission` and the AI's intake keep reading the member state.
- **CLAIM's progress** is the group's CLAIMED members, DONE at `count`, read by `Mission.run` in the
  same tick's PRODUCTION. Once it is DONE with `count` below the members, the remaining members
  stay neutral and their counts freeze (as PLANT's).
- **Data rules:** the group is neutral (owner 0) with 1 to 8 members, every one an unarmed mobile
  ground unit (no building, no aircraft, no weapon, speed above 0; spawns and SPAWN blocks): a
  neutral row sees the whole map and fires at players (`Targeting`), while no player may attack
  owner 0 (`Sim._enemy_target`), so an armed rig would shoot its claimers unanswered; `count` is 1 up to them;
  `reach` and `ticks` are above 0.
- **No save/resume of a mission exists** (a resume file naming a mission is refused, P705/P708), so
  the replay test runs a claim twice and compares the state hash after every tick.
- **No native change, no golden moves, no `STATE_FORMAT` step:** `mission_claim_progress` has been
  hashed since P701 and is sized only by a mission with a CLAIM; the scratch arrays are in
  `RUNTIME_ARRAYS` and empty between ticks; `Removal`'s flag 5 and the skip in `count_losses` touch
  only a row marked CLAIMED.

### Implementation notes (P726, 2026-12-01)
`MatchSnapshot` and `MatchSummary` for the mechanics; no sim change.
- **Copied** (out of `NOT_COPIED`, into `COPIED`, in the one `capture()` that SYNC and WORKER
  share, so the WORKER lockstep compares them too): `mission_member_state`, `mission_sites`,
  `mission_site_freed`, `mission_items` and the `mission_item_*` state, x, y, holder and found
  bits, `mission_plant_progress` and `mission_claim_progress`.
- **The fog holds in every list.** An item the mission's player (`mission_player`) has not found
  is copied masked: state -1, x, y and holder 0, and the cell in its `mission_items` record 0 (it
  lies on that cell). Every item's found bits, and an ITEM event's, are only that player's bit, so
  another player's find tells nothing; an ITEM event of an item the player has not found carries no
  state, place or holder either. The snapshot-only
  `mission_site_holding` names a site's holding building only while that player's fog shows a
  cell of its footprint or the player keeps a last-seen record of it (`ghost_id`), else 0; so a
  holding building seen once stays named on its record, and one never seen is not named.
  `mission_member_id` (P711b) still holds every member's id, the holding building's too, on
  purpose: the view gates on fog there, as the target ring does; a later multiplayer fog pass can
  mask both lists together.
- **The summary** (`from_snapshot`, a mission only): `captives_rescued` counts the EXTRACTED
  members of the sites' captive groups, each group once (two sites may share one),
  `items_delivered` the DELIVERED items.
- The mission part of `capture()` is `MissionCapture` (`game/core/`), so `MatchSnapshot` stays
  under 1,000 lines; it is empty without a mission.
- **No golden moves, no `STATE_FORMAT` step:** the snapshot is not sim state.

### Implementation notes (P725, 2026-12-01)
The convoy, in `MissionRoutes` (`game/sim/`), stacked on P726; §8 stands, these make it exact.
- **Data:** `MissionRouteDef` (id, group, 1 to 8 waypoint tiles on the map, `waypoint_reach` at
  least 1, `halt_reach` 0 or more) in `MissionRulesDef.routes` (at most 8). MissionLoad fills
  `mission_routes` (`MissionLoad.Route`: group, first tile, count, the two reaches),
  `mission_route_tiles` (x, y pairs) and sizes `mission_route_index` per route at -1. A ROUTE
  action names its route. Rules: a route's group is known and, when it is the local player's,
  LOCKED; a LOCKED group is always the local player's.
- **State:** `mission_route_index` per route is -1 before its ROUTE action, else the waypoint it
  drives to (the count when done), plus `ROUTE_HALTED` (256) while halted, so no new array.
- **Steps** (`MissionRoutes.run`, in `Mission.check` after the triggers): the lead is the group's
  lowest-id living LIVE member, so a lead that dies hands over at the same index with no new
  order; with no living member a route stays where it is (the objectives decide). With
  `halt_reach` above 0, a living row of a player other than the group's owner within that reach of
  the lead halts the route: one STOP; while it stays, nothing; when none is, one MOVE to the same
  waypoint. Otherwise, when the lead is within `waypoint_reach` of its waypoint's centre (squared,
  integers), the index steps on and the living rows get one MOVE to the next waypoint (none after
  the last). **Orders go out only on these transitions**, never every check, through
  `MissionActions.point_order`.
- **LOCKED rows take no Command:** `Sim._apply` first passes every Command through
  `MissionRoutes.unlocked`: the same Command when it names no LIVE member of a LOCKED group (no
  allocation), a copy without those ids when it names some, and null when it names only them,
  which is dropped and counted in `dropped_commands`. The recorded Command is never changed. No
  kernel sees a Command, so the twin rule of ADR 0013 does not apply here.
- **Snapshot:** `mission_routes`, `mission_route_tiles` and `mission_route_index` are copied, and
  the snapshot-only `mission_locked_ids` lists the living LOCKED members, ascending (the view's
  selection skip is P727), both in `MissionCapture` (P726), the one `capture()` SYNC and WORKER
  share.
- **No native change, no golden moves, no `STATE_FORMAT` step:** the route arrays have existed
  since P701 and are sized only by a mission with routes.

### Implementation notes (P727a, 2026-12-01)
`MissionObjects` (`game/view/`), the mechanics' marks from the snapshot (P726, P725) and P729's
art; `MissionMarkers` keeps the outlines and target rings.
- **Three layers:** the node itself on the ground at z 3, with the selection rings and under the
  rows (lying items, charge and claim rings, watch rings); its `shown` child at z 5, over the shroud
  as MissionMarkers (flare mark, route dots: the mission tells where); and its `overhead` child at
  z 31, over the rows and their bars (captive sign, carried icon, flare smoke).
- **Fog:** the sign only over `mission_site_holding` (seen, or at the point GhostMemoryLayer draws
  its last-seen record, `GhostMemoryLayer.record_point`, which MissionMarkers' ring now shares) and
  never once the site is freed; an item only once found (the snapshot masks it before); a ring only
  on a target the player sees; a watch ring only round a row of the active UNSEEN objective's
  watcher that the player sees, never on a blacked-out building (no sight disc), scaled by its
  sight over the art's 4 tiles (`type_sight` is copied now, public type data); route dots only for
  a route of the player's own group (an enemy patrol's path would cross the fog).
- **The flare** stands in each site's extraction area while a captive of it is still to bring out:
  `MatchSnapshot.mission_site_left`, snapshot only, the living members (`Mission.alive_members`)
  less the EXTRACTED, since a dead member keeps its LIVE state; the radar marks that cell in the
  smoke's signal green (`MinimapImage.FLARE_MARK`, `flare_points`).
- **Rings** take step `count * 8 / ticks`; a target is done at `ticks`, so steps 0 to 7 show and
  P729's ninth frame is never drawn. **Route dots** run every 700 milli-tiles
  along the legs from the current waypoint's predecessor on, none before the start or once done.
- The marks are found again on a new snapshot tick or match only; a frame draws what it holds,
  but a mark on a moving row (the carried icon, a watch ring) keeps the row and is drawn each frame
  at its blended point (`runner.alpha()`, relief included), as HealthBarLayer's bars.
  An item's look (`MissionItemDef.look`) comes from the scenario, as the sim never copies it.

### Implementation notes (P727b, 2026-12-01)
- **Lift-out:** a DIED record with flag 4 leaves one soft fade (the squad's leaving fade) where the
  player sees it or for the player's own; no burst, no death sound.
- **Claim change:** the CLAIMED event (P724c) leaves one flash on the vehicle where the player sees
  it. It is silent: no cue of the table fits a change of hands, and no new audio was made.
- **Convoy selection:** `SelectionModel.locked` holds the snapshot's `mission_locked_ids`
  (PlayerController sets it on each tick; a row just locked leaves the selection); `set_ids`
  never takes a locked id, so a tap, a box, a double-tap, All army and a control group never
  select a convoy row.
- **Moved to P710:** the progress words of the new kinds (P710a's card) and the convoy tap line on
  the card (P710b).

## Consequences
- Missions become possible with no new Command, no kernel change and no new probe phase; the
  sim gains one module in two steps, one hashed section, two removal marks, one event kind and one
  re-pin (exception 29).
- Every later mission is data: a map, a scenario with its rules, a menu file, mission-only types,
  words and a bot. A chapter 3 is content rows only, unless it needs a new objective kind (an append
  to the enums).
- Captives reuse the passenger table and `Carry`'s unload and eject paths, so a carrier change
  (ADR 0036 §8) is now also a mission change; `Carry`'s tests gain the captive cases in P720.
- The AI gains small mission facts in `PlayerView` and a `PLACE` step for `TutorialAi`, which
  also make scripted lessons richer.
- Seven of the twelve missions wait for the relief look gate (P691) and the props (P689b); the
  sim, meta, UI and art rows and the five flat missions do not.
- Missions never resume: a player who leaves one halfway starts it over (question 10 B), so a long
  mission is played in one sitting; the missions are kept to 6-15 minutes for that reason.
- One new rewarded placement (`mission_retry`), on explicit choice after a loss only.
- 33 PRs after this one; ROADMAP gets Phase 5b. Phase 6 and 7 move back by the
  content rows unless they run in parallel (they share only `MenuFlow` and the result screen).
- The bot runs add test time (twelve missions of up to about 9,000 ticks headless, two runs each). If
  the suite grows too slow for `verify.sh`, the bot runs move to their own CI job (P718), as the
  balance runs did.

## Alternatives considered
- **A Node-side mission director** (like `TutorialDirector`) that reads the snapshot and sends
  Commands. Rejected: it would need privileged Commands that create units, reveal the map and end
  the match, which any client could send in multiplayer; it reads the whole World, against ADR
  0020; and a replay or a restart would depend on the director being rebuilt in the same frame
  order.
- **The director as an AI seat with its own `PlayerView`.** Rejected: a player's view cannot judge
  "the captives reached the pick-up" in fog, and it still cannot spawn or end a match.
- **Mission orders as recorded Commands** (the `ScenarioOrders` path, collected by `MatchLoop`
  from a pending list the sim fills). Rejected: `Replay.play` builds no scenario orders because the
  log holds them, so the pending list must still be emptied by the sim on the same tick in a
  replay, which adds hashed state for no gain. The sim writing the order the way production writes
  a rally order is simpler and equally deterministic.
- **Script files per mission** (GDScript or a small language). Rejected: code per mission, harder
  to validate, and any clock or float would break determinism; CLAUDE.md wants data.
- **Missions judged only Node-side, as lessons are.** Rejected: the outcome would not be in the
  replay, a restart or a multiplayer game, and `match_end_tick` would never stop the Commands.
- **A new probe phase `MISSION`.** Rejected: a new id after MEMORY would run the end test after the
  tick's memory, and an id between PRODUCTION and MEMORY would need a renumbering, which the probe
  rules forbid. Inside PRODUCTION and REMOVE is enough for checks that cost nothing on most ticks.
- **A mission tag column on every row** instead of the group table. Rejected: a `ROW_ARRAYS`
  column costs every row and the compaction for a handful of rows per mission.
- **Captives as neutral rows** (owner 0) that change owner when freed. Rejected: they would stand
  on the map to be shot and seen while held, and an owner change moves a row's fog stamp, its
  targeting locks and the AI's squads; the passenger records already hide them, and the unload
  path already turns a record into a row with its id.
- **Captives that follow the rescuer by themselves** (question 14 B, not chosen). The mission
  would re-order the player's own rows every check (a player's tap would be overruled), and each
  new goal re-keys a flow field; leading them by tap is the game's normal control.
- **An item as a row** (a crate unit). Rejected: a row is targeted, separated, fogged and drawn by
  the unit layer; an item needs none of it.
- **Capturing an enemy player's vehicle or building.** Not now: an owner change of a player's live
  row touches its fog stamp, its targeting locks, the production tabs and power of a building,
  `had_producer`, the last-seen records and the AI's squads. `CLAIM` takes only neutral vehicles,
  which come back with the same id through the unload path's insert.
- **Recovering a downed aircraft as a flying unit.** Rejected: a claimed aircraft needs a pad and
  ammo state (ADR 0036 §5); the flight recorder as an item gives the same story at no cost.
- **Missions on generated maps.** Rejected: Michael's rule of 2026-11-28; a mission's goals are
  placed on a known map.
- **Mirrored chapters** (the same missions with the sides swapped). Rejected by Michael's answer:
  the missions must be different.
- **Teams and allied AI players** (an enemy base and a separate raider seat). Not now: every other
  player is an enemy today, and alliances touch targeting, fog and the outcome. The scripted waves
  of §5 cover the need.
- **Per-mission difficulty choice** (question 4 C, not chosen): three times the tuning and the bot
  runs.
- **Resuming a mission** (question 10 A, not chosen). The log replay would work for a mission, but
  Michael chose the lesson's rule: a mission left halfway starts over.
- **A rewarded hint** (question 9 B, not chosen) and the generic "+500 starting credits" bonus in
  missions (it would apply to any mission, unasked, and change the stars).
- **One sender line per side** ("FIELD COMMAND", "GRID CONTROL"; question 12 A, not chosen):
  Michael chose a named commander per side.

## Questions for Michael
All answered. Michael's words, verbatim: questions 1 to 3 on 2026-11-29 (quoted in full under
"Michael's request", item 3); questions 4 to 15 on 2026-11-29: "A til alle, C på 9, B på 10, B på
12, B på 13" ("A to all, C on 9, B on 10, B on 12, B on 13").

1. **Where missions go: A** (2026-11-29). Missions ship with the launch, in a new Phase 5b before
   launch; the GDD lets missions in and keeps a full story campaign beyond the launch chapters out
   of version 1.
2. **Chapter side: a chapter per side** (2026-11-29). Ironward and Facet each get their own chapter
   at launch, with different missions, not mirrored copies (§19). Not chosen: one side only, or
   switching sides per mission.
3. **The missions: more creative and more varied** (2026-11-29). Rescue captives and find
   something on the map are added, with scouting, sabotage, staying unseen, claiming and the convoy
   (§6 to §8); no two missions of a chapter share a main goal kind (§1, §19). Not chosen: the six
   missions of revision 1.
4. **Difficulty and stars: A** (2026-11-29). One tuned difficulty per mission; up to three stars
   (win, all bonus goals, a fast win). Not chosen: B, a DONE mark only; C, Easy, Normal and Hard
   per mission.
5. **Unlocking: A** (2026-11-29). The first mission of each chapter is open from the start; inside
   a chapter, each next one opens when the one before is won; the two chapters do not wait on each
   other. Not chosen: B, Facet's chapter after Ironward's; C, all open.
6. **XP: A** (2026-11-29). The first win pays 120 XP, each star 30 XP the first time; losses and
   replays pay nothing (2,520 XP in all with 6 + 6). Not chosen: B, like a skirmish every time; C,
   no XP.
7. **Trophies: A** (2026-11-29). Three new ones, "The Treadline" (Ironward's chapter won), "Still
   Air" (Facet's chapter won) and "Full Marks" (all 36 stars), no reward. Not chosen: B, one "All
   missions" trophy and "Full Marks"; C, none.
8. **Main menu and side choice: A** (2026-11-29). A new MISSIONS item right under Continue, as the
   first item; the Missions screen has two side tabs (IRONWARD, FACET) and opens on the side played
   last (the first time: Ironward). Not chosen: B, a side choice screen first; C, MISSIONS under
   Skirmish.
9. **Ads in missions: C** (2026-11-29). As skirmish (the capped interstitial only after a finished
   mission, no menu start-credits bonus, Double XP only when XP was paid), plus a rewarded "Retry
   with +500 credits" after a loss, on explicit choice, with no third star on that try (§16, row
   P733). Not chosen: A, no new rewarded offer; B, a rewarded hint.
10. **Leaving a mission halfway: B** (2026-11-29). It restarts, like a lesson; no resume (§13). Not
    chosen: A, resume like a skirmish.
11. **Map look: A** (2026-11-29). The flat missions come first (with 6 + 6: Cold Start, Night Crew,
    Silent Parks, Open the Yard and Glass Farm); the seven others use high ground, bridges, woods
    and houses and wait for the landscape's look gate. Not chosen: B, all flat now.
12. **Who speaks: B** (2026-11-29). One original named commander per side; the two names are
    screened in Phase 7. Proposed: Ada Ferrow (Ironward) and Teo Saarel (Facet), for Michael to pick
    or change (§15). Text only; a voice needs a new ADR. Not chosen: A, "FIELD COMMAND" and "GRID
    CONTROL" lines.
13. **Missions per chapter: B** (2026-11-29). 6 + 6: Ford Run (`REACH_AREA`, the self-driving
    convoy, row P725) joins Ironward and Glass Farm (`SURVIVE`) joins Facet (§19, §20). Not chosen:
    A, 5 + 5 (the architect's recommendation); C, 4 + 4.
14. **Freed captives: A** (2026-11-29). They become the player's own unarmed units: they gather
    beside the holding post, the player leads them by tapping, and they can ride a Linecar or Bunk
    Wagon. Not chosen: B, they follow by themselves.
15. **Where a hidden object lies: A** (2026-11-29). The same place on every try, set in the
    mission's data. Not chosen: B, one of two or three marked places per try.
