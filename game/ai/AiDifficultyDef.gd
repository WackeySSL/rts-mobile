class_name AiDifficultyDef
extends Resource
## One difficulty level of the opponent AI (ADR 0030 section 6, plan row P175): the only thing that
## differs between Easy, Normal and Hard. One code path reads it; the script defaults are Normal's
## file (`data/ai/difficulty/normal.tres`, a data test pins them equal) but for the fields that are
## off by default (`mend_below_percent`, `mend_floor`: the `perf_ai` frozen files name neither;
## the `perf_ai_4b` copies set each level's shipped pair, plan P304). A
## controller copies these into ints when it is made and keeps no Resource. Times are ticks at
## 15 Hz, values are credits.

## The level's name, for logs and tests.
@export var id: StringName = &"normal"
## Which build order of the faction's `OpponentDef` the level plays: 0 weak, 1 standard, 2 strong.
@export var build_order_tier: int = 1
## The age a sighting or a threat must have in the memory before it is acted on.
@export var reaction_ticks: int = 30
## Harvesters kept per own refinery (the refinery's free one included).
@export var harvesters_per_refinery: int = 2
## The caps of the loop that follows the build order.
@export var refineries_max: int = 2
@export var factories_max: int = 1
@export var defences_max: int = 2
## The scout: the first tick it may go and the ticks between two trips; an interval of 0 sends none.
@export var scout_first_tick: int = 1800
@export var scout_interval_ticks: int = 2700
## Waves: the earliest first launch, the army value (credits, scaled by hp) that launches it, how
## much more each later wave asks in percent, and the start jitter drawn from the AI's stream.
@export var wave_first_tick: int = 4050
@export var wave_first_strength: int = 4000
@export var wave_growth_percent: int = 25
## The most army value (credits, scaled by hp) one wave takes from the home squad; the rest stays
## home for the next wave. 0 = no cap (the whole ready squad marches). Not applied in the all-in.
@export var wave_max_value: int = 0
@export var wave_jitter_ticks: int = 300
## From this tick every combat unit joins the waves (it ends stalemates).
@export var all_in_tick: int = 8100
## A wave pulls back below this percent of its launch value, or when the enemy value near it
## passes this percent of its own. 0 = never. Only while the press is off (`press_trade_percent`
## 0: Easy and the frozen files). With the press on (Normal, Hard) the two only make a beaten wave
## hold (`AiPress.hold`), `collapse_percent` and `collapse_ratio_percent` below are what pull it
## home, and `retreat_ratio_percent` still drives the recall of a wave to a threat at the base.
## From `all_in_tick` no wave is pulled back at all (row 146).
@export var retreat_percent: int = 25
@export var retreat_ratio_percent: int = 350
## Unit control: a unit under this percent of its hp steps back (0 = never), and groups focus the
## weakest seen enemy in reach (0 or 1).
@export var unit_retreat_hp_percent: int = 0
@export var focus_fire: int = 0
## How far the unit mix shifts toward counters of what was seen, in percent.
@export var counter_percent: int = 30
## Whether the level builds and fires its side's superweapon (0 or 1).
@export var uses_strike: int = 1
## Whether the level fires the map sweep of its space centre (0 or 1; ADR 0062 section 8, plan row
## P848). 0 by default, so the `perf_ai` frozen files play as before.
@export var uses_sweep: int = 0
## Building repair (ADR 0037 section 4, plan row P274): `AiEconomy` switches a building's `MEND` on
## when its hp is under `mend_below_percent` percent of the maximum (0 = never, the script default,
## so the `perf_ai` frozen files play as before; 100 = any damage) while the credits left after the
## think's spending and the economy's hold are above `mend_floor` (credits; a building that costs
## nothing goes on whatever they are). It never switches off. Easy mends nothing.
@export var mend_below_percent: int = 0
@export var mend_floor: int = 0
## Ground support (ADR 0037 sections 5 and 6, plan row P283; off by default like the mend pair, so
## the `perf_ai` frozen files play as before). `repair_retreat_percent`: `AiRepair` sends a damaged
## own ground vehicle that is not in a wave's fight to the repair building with `REPAIR` while its
## hp is under this percent of the maximum (0 = never), and back to the staging point when repaired.
## `medic_per_squads`: `AiProduction` keeps one medic squad per this many own armed infantry squads
## (0 = none), and `AiRepair` sends the medics with each wave. Easy uses neither.
@export var repair_retreat_percent: int = 0
@export var medic_per_squads: int = 0
## 1: the members of a retreating wave are sent to repair too (Hard; ADR 0037 section 5).
@export var repair_wave_retreat: int = 0
## Air and tech (ADR 0036 section 14, plan row P250; off by default like the fields above, so the
## `perf_ai` frozen files play as before). `aa_per_seen_aircraft`: `AiEconomy` wants one anti-air
## building per this many enemy aircraft seen at once (the most it has seen), at most `aa_max` (0 =
## none). `research_floor`: `AiProduction` researches the next upgrade, in data order, that changes
## a unit it owns, one at a time, while its credits left stay above this (0 = no research). Easy has
## no engineering centre, so it never researches.
@export var aa_per_seen_aircraft: int = 0
@export var aa_max: int = 0
@export var research_floor: int = 0
## The tech gate (plan row P250b): an order step that is a tech building (the airfield, the
## engineering centre or the space centre, found by their role) does not start while the own army's
## value (`AiMemory.army_value`) is under this; the steps after it wait too, the loop and the
## anti-air wish go on. 0 = no gate.
@export var tech_army_value_min: int = 0
## Hold position (ADR 0037 section 15, plan row P300; off by default like the fields above, so the
## frozen files play as before): 1 = `AiHold` sets the types of `OpponentDef.hold_types` to hold
## while they are in a wave and releases them when the wave ends. Easy uses none.
@export var hold_in_waves: int = 0
## Close-out (plan row P250c; off by default like the fields above, so the frozen files play as
## before): while no enemy producer is seen or remembered and the mirror estimate has been explored,
## `AiSearch` sends the wave to the nearest unexplored sector of the enemy half; a sector the wave
## has not explored after marching this many ticks since the pick is given up. 0 = off. Easy does
## not search.
@export var search_hold_ticks: int = 0
## Close-out on generated maps (the lead's row after the generated sweep; 0 by default like the
## fields above, so the frozen files play as before). With `search_explored_percent` above 0 a
## sector counts as searched once that percent of its cells is explored (0: its centre cell, as
## P250c), the wave walks to the sector's unexplored cell nearest its goal that the Headquarters'
## ground reaches (`ReliefFacts.ground`; a sector with none is given up at once), and once the enemy
## half is searched the own half is searched too. With `search_stale_ticks` above 0, once nothing
## is left to search and no enemy row has been seen for that many ticks, the P866 re-sweep runs from
## the mirror point without a seen HQ vehicle (it needs `search_visit_tiles` above 0).
@export var search_explored_percent: int = 0
@export var search_stale_ticks: int = 0
## Assembly (review row AI2a; off by default like the fields above, so the frozen files play as
## before): a wave goes first to a point `assembly_tiles` plus the seen defences' reach short of its
## goal and on once `assembly_percent` of its value is within `assembly_reach_tiles` of it, or
## `assembly_ticks` after the launch (`AiAssembly`). `assembly_tiles` 0 = off.
@export var assembly_tiles: int = 0
@export var assembly_reach_tiles: int = 0
@export var assembly_percent: int = 0
@export var assembly_ticks: int = 0
## The window round the goal, in percent of the defence radius, whose armed enemy buildings (seen
## or remembered) push the assembly point back out of their reach (0: none counted).
@export var assembly_window_percent: int = 0
## Press (AI2a, off by default): with `press_trade_percent` above 0 the retreat tests above no
## longer pull the wave home (a beaten wave holds) and only a collapse does: `collapse_percent` of
## the launch value left, or the seen foes near it over `collapse_ratio_percent` of it while the
## wave is not winning the trade (its kills, estimated from the view with `press_sight_margin_milli`
## off each watcher's sight, under `press_trade_percent` of its losses; `AiPress`). 0 = off.
@export var press_trade_percent: int = 0
@export var collapse_percent: int = 0
@export var collapse_ratio_percent: int = 0
@export var press_sight_margin_milli: int = 0
## The recall (P180b) needs the threat at the base to outweigh the home squad plus this percent of
## the wave in the field (AI2a; 0: the home squad alone, as before).
@export var recall_wave_percent: int = 0
## Siege (review row AI2b, off by default): once the wave's front is within `siege_radius_tiles` of
## a seen enemy building, it attacks the armed building whose range covers it (fewest hp first),
## else the nearest producer, unless the seen enemy units within half the defence radius of the
## front are worth more than `siege_units_percent` of the wave (`AiSiege`). 0 = off.
@export var siege_radius_tiles: int = 0
@export var siege_units_percent: int = 0
## Close-out finish (the lead's row after the generated sweep, M1; 0 by default like the fields
## above, so the frozen files play as before): while the siege keeps its target and no seen enemy
## unit is near the front, the wave's members out of their weapon's range of it get the siege's
## `ATTACK_MOVE` to its cell again, at most once each this many ticks (one Command, one flow key per
## class: the group's cell). The siege also passes over an armed building whose ring the
## Headquarters' ground does not reach (`ReliefFacts.ground`). 0 = off.
@export var siege_finish_ticks: int = 0
## The last stand (plan row P866, ADR 0063 section 11; 0 by default like the fields above, so
## the frozen files play as before): an own row within this many tiles of the enemy HQ vehicle's
## last seen tile, with the vehicle not seen, clears that memory, and from then on, with no producer
## known and no unexplored sector left to search, `AiSearch` re-sweeps the map's sectors nearest
## that tile first; a sector counts as swept when an own row comes this close to its centre, or
## once the wave has marched `sweep_hold_ticks` since its pick (0: never given up). 0 turns off
## only the look and the re-sweep: a seen deployer is still offered as the base estimate, but its
## last seen tile is kept for good and nothing is re-swept.
@export var search_visit_tiles: int = 0
@export var sweep_hold_ticks: int = 0
## Mines (ADR 0037 section 8, plan row P295; off by default like the fields above, so the frozen
## files play as before): `AiMines` keeps this many own mines laid on the own half of the route and
## this many minelayers (0 = none, Easy), and `mine_scout_ahead` 1 sends an idle layer, which never
## sets a mine off and finds mines within its detect range, ahead along the route (Hard).
@export var mine_target: int = 0
@export var mine_layers: int = 0
@export var mine_scout_ahead: int = 0
## Drone squads in the waves (row 218 PR 1, Michael 2026-12-15; 0 by default like the fields above,
## so the frozen files play as before): `AiProduction` keeps up to this many of the def's
## `drone_type` alive or queued, once the airfield is owned and while the enemy's known dedicated
## anti-air (weapons that hit low air and not the ground) is below `aa_max`, the same knob as the
## own anti-air cap; they join the squads and the waves like any squad. Easy 0, Normal 2, Hard 4.
@export var drones_max: int = 0
## Spend priority (review row AI2d; off by default like the fields above, so Easy, Normal and the
## frozen files play as before). `rebuild_army_percent`: while a threat stands at the base,
## `AiEconomy` does not want a lost building again that is no producer, refinery or power plant
## while the own army value is under this percent of the seen enemy value near the threat (0 = it
## always rebuilds at once). `hold_order_only` 1: the economy keeps credits out of production's
## budget only for the next step of its build order, not for the loop's extras or anti-air.
@export var rebuild_army_percent: int = 0
@export var hold_order_only: int = 0
## Depleted ore (plan row 104, Michael 2026-12-09; off by default like the fields above, so the
## frozen files play as before): 1 has `AiEconomy` read the stage a player sees of each explored ore
## cell (`PlayerView.ore_stage`) and pass over DRY cells when it aims a refinery, unless every known
## own-kind cell is DRY, and rank the aim again at each refinery it places instead of keeping the
## first one for the match.
@export var ore_stage_aware: int = 0
## Refinery fallback order (plan row 106; 0 by default like the fields above, so the frozen files
## play as before): 1 = a refinery that reaches the plain dense fallback once the side has a
## complete refinery tries the tiles in walk order from the known own-kind ore (`AiEconomy`'s
## `_dense_by_walk`, as a head that left a slot with no walk does); the first refinery keeps the
## ring order, since little ore is known that early. 0 = ring order always.
@export var walk_after_refinery: int = 0
## No lane cut (plan row 134; 0 by default like the fields above, so the frozen files play as
## before): above 0, `AiEconomy` places no building other than a refinery where it would cut an own
## refinery's dock off the known own-kind ore, or lengthen that walk by more than this many tenths
## of a tile (10 a straight tile step, 14 a diagonal one). 0 = off.
@export var dock_cut_max: int = 0
## The exit guard (plan row 150; 0 by default like the fields above, so the frozen files play as
## before): above 0, `AiEconomy` places no building other than a refinery where it would cut the
## walk from the own Headquarters' ring to the enemy base estimate (its mirror under the map's
## symmetry) from some walk to none, for a ground move class the player fields (`AiExitGuard`).
## 0 = off.
@export var exit_guard: int = 0
## The producers' exits (P1215-2; 0 by default like the fields above, so the frozen files play as
## before): above 0, with `exit_guard` on, the guard also keeps the exit cell of every own building
## that makes ground units walkable to the enemy base estimate and refuses a new producer whose exit
## has no walk there (`AiExitGuard.producers`), so no squad is born into a pocket. 0 = off.
@export var exit_guard_producers: int = 0
## The pocket guard (plan row 210; 0 by default like the fields above, so the frozen files play as
## before): above 0, with `exit_guard` on, no building, a refinery included, may close in a region
## of at most this many tiles the player's own ground units, its producers' spawn cells or the
## Headquarters' ring, where they walked to the enemy base estimate (`AiExitGuard.pockets`; a larger
## region counts as open ground). 0 = off.
@export var exit_guard_pockets: int = 0
## The adaptive cap (ADR 0069, accepted; plan row ADAPT3; 0 by default like the fields above, so
## the frozen files play as before): with `adapt_army_percent` above 0, in a Skirmish (the runner's
## `adapt_target`), the computer queues no army unit once its army value would pass this share of
## the human's strength: army value plus `adapt_defence_percent` of the armed-building value, the
## peak of the last `adapt_window_ticks` ticks, never under `adapt_floor`. A wave then needs only
## `adapt_wave_percent` of that cap (0: the level's own strength rule). It only holds back; Hard
## has 0. `AiAdapt`.
@export var adapt_army_percent: int = 0
@export var adapt_defence_percent: int = 0
@export var adapt_floor: int = 0
@export var adapt_window_ticks: int = 0
@export var adapt_wave_percent: int = 0
## The counter share (`counter_percent`) while the cap is above `adapt_floor`, so against a player
## who is no beginner (row 278; 0: the level's own, so the frozen files and the computer-against-
## computer runs play as before): a smaller army of a better mix, against what the side has seen
## itself. Normal has 60, Easy and Hard 0.
@export var adapt_counter_percent: int = 0
## The refinery rescue price (plan row 238, Michael 2026-12-16; 0 by default like the fields above,
## so the frozen files play as before): 1 = in a Skirmish at this level the human seat, with no
## refinery, no harvester and fewer credits than a refinery costs, may buy one for the credits it
## has (`Rescue`; MatchRunner sets `World.rescue_seat`). Easy has 1, Normal and Hard 0.
@export var refinery_rescue: int = 0
## Recovery from a raid (row 278, Michael 2026-12-23; 0 by default like the fields above, so the
## frozen files play as before): 1 = in a Skirmish against a human, a computer that has lost its last
## harvester and cannot pay for a new one cancels queued items, then sells its radar and defences,
## until it can (`AiRecover`). Normal has 1, Easy and Hard 0.
@export var raid_recovery: int = 0
## HQ rebuild (plan row P867, Michael's answer 6 A; 0 by default like the fields above, so the
## frozen files play as before): 1 = with no Headquarters left but a vehicle factory and the radar,
## `AiRebuild` queues one HQ vehicle and deploys it at the last Headquarters' origin or the first
## tile there that the known ground accepts. 0 = never (Easy).
@export var rebuild_hq: int = 0
## The air army (plan row P251, ADR 0036 section 14; 0 by default, so the frozen files keep their
## aircraft on the pads). `raid_size`: the bombers of one raid, sent once that many stand on their
## pads with full ammo (0 = no raids). `raid_aa_radius_tiles`: the radius round a target in which
## seen and remembered anti-air counts against it. `air_retreat_percent`: an aircraft in a fight
## under this share of its hit points goes home with REPAIR (0 = never). `air_guard`: 1 = fighters
## attack an enemy they can hit within the defence radius of the Headquarters. `air_escort`: 1 =
## idle fighters fly with each raid (Hard).
@export var raid_size: int = 0
@export var raid_aa_radius_tiles: int = 0
@export var air_retreat_percent: int = 0
@export var air_guard: int = 0
@export var air_escort: int = 0
## The most Commands one think sends: Easy's slow hands.
@export var commands_per_think_max: int = 8
## Income of the player in percent: never over 100 (ADR 0030 section 8, answer 1 C), and under it
## on Skirmish Easy only (its note of row 276).
@export var income_percent: int = 100
