class_name RulesDef
extends Resource
## Every tuning int of the sim (Phase 2: ADRs 0007-0010, Phase 3: ADR 0018). The instance is
## res://data/rules.tres, where all tuning happens. These defaults equal the frozen
## res://data/dev/arena/rules.tres, not the shipped file (a test pins both), so a tuning row leaves
## a hand-built World's numbers alone. World copies the ints under these names at match start.
## Times are ticks and distances are milli-tiles.

## Targeting: a unit scans for a target when (tick + stagger) % retarget_period_ticks == 0
## (its ordinal among its owner's spawns; the id until row 132).
@export var retarget_period_ticks: int = 5
## Fog: each player's fog updates once per this many ticks.
@export var fog_period_ticks: int = 3
## Movement: a unit checks the straight line to its goal every this many ticks.
@export var line_check_period_ticks: int = 5
## Flow fields: cells settled per tick, and the number of cached fields.
@export var flow_cells_per_tick: int = 512
@export var flow_cache_size: int = 8
## Separation: overlapping neighbours used, units looked at, the share (percent) of a push that
## an idle unit takes next to a moving one, the push cap per axis and the divisor of the
## near-coincident distance.
@export var separation_neighbours: int = 8
@export var separation_scan: int = 16
@export var separation_idle_share: int = 75
@export var separation_push_max: int = 60
@export var separation_coincident_divisor: int = 4
## Stall: ticks without progress, within this many formation spacings of the goal, before a unit
## goes idle where it stands.
@export var stall_ticks: int = 15
@export var stall_range_spacings: int = 2
## Yield on a field (P697f): a unit that follows a field and has a next tile yields when it has not
## entered a cell nearer its goal (a lower field cost) for as long as it takes to cross this many
## tiles at its own speed (`field_stall_tiles * 1000 / speed` ticks): for `stall_ticks` plus its
## cell's cost modulo `2 * stall_ticks` ticks it has no intent, keeps its order, and resumes. Two
## units nose to nose at a building's corner, each one's intent cancelled by the other's push, never
## part otherwise. 0 turns it off.
@export var field_stall_tiles: int = 3
## An attack field is re-keyed when the target moves this far (milli-tiles) from its goal.
@export var attack_rekey_milli: int = 4000
## Capacities: projectile slots and unit rows.
@export var max_projectiles: int = 512
@export var max_rows: int = 256

## Phase 3 economy, production and building rules (ADR 0018 section 9). World copies them like the
## ints above (World.RULE_SCALARS, plan row P70); the rules that read them come with plan rows P73
## to P77.
## Credits: a player starts with start_credits.
@export var start_credits: int = 2000
## Ore fields: every ore cell starts with ore_start units, holds at most ore_cell_max and gains
## one unit on each tick with tick % ore_regrow_ticks == 0.
@export var ore_start: int = 20
@export var ore_cell_max: int = 20
@export var ore_regrow_ticks: int = 150
## ADR 0061 section 3: the units a cell gains on a regrowth tick, and the percent of ore_start,
## ore_cell_max and that gain a MIXED match (two harvest kinds) uses. 100 since fields are whole
## (2026-12-01): a side mines its own fields whole. WorldLoad.apply_ore_yield writes the effective
## values; the percent stays as the data lever.
@export var ore_mixed_percent: int = 100
@export var ore_regrow_units: int = 1
## One unit of ore is worth this many credits.
@export var credits_per_ore: int = 25
## Harvesters: ticks per unit mined and per unit unloaded (staggered), the distance (milli-
## tiles) from an ore cell's centre and from a dock within which a harvester has arrived, the wait
## before it looks for ore again, the wait before an idle one resumes (0 = never), and how far
## from a HARVEST point it takes an ore cell.
@export var harvest_ticks_per_ore: int = 3
@export var unload_ticks_per_ore: int = 1
@export var harvest_reach_milli: int = 1200
@export var dock_reach_milli: int = 1500
@export var harvest_retry_ticks: int = 15
@export var harvest_resume_ticks: int = 75
@export var harvest_pick_milli: int = 3000
## Power: a queue advances at this percent of its rate while a player uses more than it makes.
@export var low_power_percent: int = 50
## Production and building: items per queue, how far (tiles) from an own building a new one may
## stand, and the caps of mobile rows, building rows and last-seen building records per player.
@export var queue_slots: int = 5
@export var build_reach_tiles: int = 4
@export var unit_cap: int = 75
@export var building_cap: int = 40
@export var ghost_cap: int = 40

## Place-first construction (ADR 0026 section 12): a site starts at this percent of its type's hit
## points and rises with the work, a cancelled site refunds this percent of its price, and a player
## builds this many sites at once.
@export var construct_start_hp_percent: int = 10
@export var construct_refund_percent: int = 75
@export var construction_sites_max: int = 1

## Building sale and repair (ADR 0037 sections 3 and 4). Inert at these defaults: a sale pays
## nothing and a mend gains no hit points, so a scenario that sets none of them plays as before. A
## sale pays `sell_refund_percent` of the price at full health (less at lower hp), a mending
## building gains `mend_hp` every `mend_period_ticks` (staggered) for `mend_cost_percent` of
## the price of the hit points gained.
@export var sell_refund_percent: int = 0
@export var mend_hp: int = 0
@export var mend_period_ticks: int = 15
@export var mend_cost_percent: int = 30

## Carriers (ADR 0036 sections 3 and 8): the size of the passenger table, the squads aboard carriers
## at most. Inert at 0: no squad can board, so a scenario that sets none plays as before.
@export var passenger_cap: int = 0
## How near a squad must be to its carrier to board, in milli-tiles (ADR 0036 section 8). Inert at
## 0: nothing is within reach.
@export var load_reach_milli: int = 0
## The radius, in tiles, of the ring an unloading carrier searches for free cells (ADR 0036 section
## 8). Inert at 0: no cell is searched and the squads stay aboard.
@export var unload_reach_tiles: int = 0

## Mines (ADR 0037 section 8). Inert at `mine_cap` 0: no mine can be laid. Per player: the most laid
## mines; ticks to lay one, to arm it and to sweep one; the most enemy mines a player records.
@export var mine_cap: int = 0
@export var mine_lay_ticks: int = 22
@export var mine_arm_ticks: int = 15
@export var sweep_ticks: int = 30
@export var mine_known_cap: int = 24

## The most credits a match setup may add to one player's start (the Phase 6 grant, plan P512).
## 0 grants nothing; `WorldLoad.set_bonus_credits` clamps to it.
@export var bonus_credits_max: int = 0

## Vision cut (ADR 0047 section 2): 1 = a blacked-out building (`offline_until` above the stamp)
## has no sight disc, 0 = it keeps it. The frozen arena's rules leave it at 0.
@export var blackout_sight_cut: int = 0

## Relief (ADR 0055 sections 2 and 6). A ramp cell and every cell within `ramp_clearance_tiles` of
## it (steps along the grid axes) is not buildable. A ramp is `ramp_width_min` to `ramp_width_max`
## cells across and 1 to `ramp_length_max` cells long (MapRelief.validate).
@export var ramp_clearance_tiles: int = 1
## Sight up (ADR 0055 section 4, amended 2026-12-16): a ground unit on low ground sees the `HIGH`
## and `CLIFF` cells within this many tiles of itself (centre to centre, inside its sight radius),
## so at a plateau's edge it clears the cliff band and the first plateau cells. Farther up it sees
## nothing, as before. 0 = the original rule; ramp, high and air viewers are unaffected.
@export var sight_up_tiles: int = 0
@export var ramp_width_min: int = 2
@export var ramp_width_max: int = 8
@export var ramp_length_max: int = 2
## A corner ramp (ADR 0055 amendment R2) is `ramp_corner_depth_min` to `ramp_length_max` cells deep;
## each of its arms is `maxi(ramp_width_min, depth + 1)` to `ramp_width_max` long.
@export var ramp_corner_depth_min: int = 2
## Whole fields (ADR 0061 section 2, as amended 2026-12-01): a field is all one harvest kind, and
## two fields of different kinds keep at least `ore_kind_gap_tiles` empty tiles between them (the
## fixed-map data test and the generator's check read it; the sim does not).
@export var ore_kind_gap_tiles: int = 6
## The gate of a factory with a door (ADR 0060 section 2): ticks the gate takes to open before the
## waiting unit is born, and the most drive-out steps any building and unit pair may need.
@export var exit_wait_ticks: int = 4
@export var exit_max_ticks: int = 30
## Artillery splash (ADR 0064 section 2): the percent of a shell's hit that every other enemy unit
## inside the weapon's `blast_milli` of the landing point takes. 0 = no splash anywhere. A data test
## keeps it in 0..100.
@export var splash_percent: int = 0
## Tread contact (ADR 0070): the least steering step (milli-tiles) at which a vehicle crushes, and
## the most rows one crusher looks at per tick. 0 = dormant.
@export var crush_min_step_milli: int = 0
@export var crush_scan: int = 0
