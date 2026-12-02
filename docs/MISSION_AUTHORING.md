# Authoring a mission

Notes for whoever adds or changes a single-player mission (ADR 0056, plan rows P713-P732). Every
file below is data, so no number lives in code (CLAUDE.md rule 5). The rules here are the ones the
tests enforce; ADR 0056 is the source of truth for what each kind, trigger and action does.

## The files of a mission `<id>`

A mission's id is `c<chapter>m<place>` (`c1m3`) and is a save key forever.

| File | What it is |
|---|---|
| `data/missions/<id>.tres` | `MissionDef`: chapter and place, the side, the scenario path, the local seat, the opponents and their levels (one per seat but the local one), the fixed seed and `par_ticks` |
| `data/missions/catalog.tres` | `MissionCatalog`: the chapters (one per side, in order) and their missions in place order |
| `data/scenarios/mission_<id>.tres` | The match: spawns (with `group`), `data/rules.tres`, and the `MissionRulesDef` as a sub-resource: areas, groups, objectives, triggers and their actions, messages, forbidden types, and the captive sites (P720) and items (P722) |
| `data/maps/mission_<id>.tres` | The ground (`MapDef`): rows, heights where relief helps, field kinds |
| `data/missions/ai/` | The enemy's defs: data copies of an `OpponentDef` or a `TutorialScriptDef`, never code |
| `data/missions/text_en.tres` | The English words by key: `mission.<id>.title`, `.hook`, `.brief`, every objective's `text_key` and every message key. Name a card as `{type_id}`, never by its display name |
| `tests/missions/bots/<id>.tres` | The bot that clears it (see "The bot"); never shipped |

Missions are not symmetric and are not in the fairness test. Keep them out of the balance sets.

## The rules the tests enforce

`MissionRules.problems` (at load; a mission with a problem loads no mission at all) checks the ids,
the references between areas, groups, objectives, triggers, actions, sites and items, the bounds
(12 areas, 16 groups, 64 members, 16 flags, 8 visit areas, 4 sites, 8 items, a check period of 1 to
15), no SPAWN of a building or with jitter, no ORDER to the local player's group, and a
`KEEP_GROUP` FAIL on the local player's force in a mission with no base. The site and item rules
are listed on `MissionRules._check_site` and `_check_item`.

The mission data test (`tests/missions/test_mission_data.gd`, `MissionChecks`) adds what needs a
World, a path search, the words or the catalog:

- The words of the title, hook, brief, every objective and every message are in the table.
- One opponent per seat but the local one, none null.
- No spawn has jitter; every unit of a spawn or of a SPAWN block stands on the map on a cell its
  move class can use; every SPAWN arrival and order target is a ground cell.
- Every area has a cell a ground unit (TRACKED or FOOT) reaches from the local player's first unit.
- Per side, the scripted units (spawns and SPAWN blocks, no buildings) are at most 110, so
  production keeps room in the 150-unit budget. The captives count on the local player's side
  (passenger records count toward the unit cap).
- Every captive site musters on a cell a foot unit can stand on.
- Every item has a cell within its `pick_reach` that a foot unit reaches; an item on a house cell
  (`H`, blocked) needs a `pick_reach` of at least 1,500, so a unit beside the house takes it.
- The files are where the table above puts them.
- **The main goal rule:** a mission's main goal kind is the kind of its first PRIMARY objective, and
  no two missions of a chapter share one.

A type forbidden to a computer side is passed over by its build order and production (P706), but
the requirements still hold: forbid its power plant and the refinery and barracks that need one can
never be built either. Forbid only what the side can do without.

The standard producer rule stays on in every mission: losing the last producer loses, and an enemy
with no producer left is beaten even with a primary open. Make the enemy's producers part of the
goal, or give the enemy none.

## Map workflow

1. Start from nothing, or freeze a generated map to edit by hand. The freezer makes the map the
   skirmish screen makes from the same map code (landscape type, seed, size):

   ```
   godot --headless --path . res://tools/missions/freeze_map.tscn -- \
     --type=kestrel_flats --seed=1234 --size=48 --out=res://data/maps/mission_c1m3.tres
   ```

   The frozen file is a plain `MapDef`; it no longer depends on `MapGen.VERSION`. The tool lives in
   `tools/missions/`, which no export preset packs and CI never runs.
2. Edit the `rows` (one character per tile: `.` grass, `:` sand, `^` scrub, `#` rock, `~` water,
   `o` ore, `=` bridge, `H` house) and the `heights` (`0` low, `r` ramp, `1` high) by hand. No
   straight rock lines or rings (ADR 0055 section 13): rock only as relief, water and woods as
   obstacles.
3. `MapDef.validate` and the data test must pass: spawns on passable cells, areas reachable.

## Objectives, triggers and words

- A mission ends in the sim: the end comes from the objectives (ADR 0056 section 4), never from
  the view. BONUS objectives never end it; they give the second star.
- Triggers fire in index order; a trigger's actions run in list order; `after` and `delay_ticks`
  chain them. A SPAWN's units get one arrival order; an ORDER never moves the local player's
  units.
- The enemy's controller takes a scripted unit into its own army the first time it sees it at rest
  (P706). A group that must wait for a later scripted ORDER (an ambush, a guard post) is therefore
  `AI_KEEP`, which its controller never touches.
- Messages are text keys; the view signs them with the side's commander.
- Every number (ticks, counts, reaches, credits) is in the scenario file.

## The bot

A mission's bot is an `AiDef` on the local player's seat, usually a `TutorialScriptDef`: its steps
(a trigger over what the player's `PlayerView` shows, then QUEUE, ATTACK_MOVE, MOVE or STOP) play
the mission as a player would, through Commands only. P706 adds the mission triggers (`FLAG`,
`OBJECTIVE`) and the PLACE action. Keep it simple and deterministic: the bot proves the mission
can be cleared, it is not a good player.

The clear and loss harness (`tests/missions/support/mission_harness.gd`) plays a mission headless
with its bot on the local seat and the `MissionDef`'s opponents on the others, through the smoke
run's loop (`AiDriver.lagged_tick`, then `MatchLoop.step`), and reports `win`, `loss` or `stall`
and the ticks played. Every mission needs:

- a **clear test**: the bot wins on the mission's seed and two more, well inside the time it gives;
- a **loss test**: a passive bot (no orders) or a reckless one loses by the mission's own lose
  condition (the timer, the lost captives, the lost ridge, the alarm, the lost base) before the
  cap.

`tests/missions/test_mission_harness.gd` shows both on the crafted fixture
(`tests/missions/support/fixture_mission.gd`). The **Mission bots** workflow
(`.github/workflows/missions.yml`, P718) plays every mission's bot on its own seed and seeds 1-2
(more by hand: Run workflow, seeds up to 20) under both sims with the same harness, on a PR or a
push to `main` that touches the missions, and reports each mission's wins, losses, stalls, shortest
and longest win and par time in the job summary. A mission with no bot at
`tests/missions/bots/<id>.tres` fails it. Sessions never run it.
