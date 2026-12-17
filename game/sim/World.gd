class_name World
extends RefCounted
## Simulation state (ADR 0007 section 2, ADR 0017 section 3): struct-of-arrays, integers only;
## positions are milli-tiles (1 tile = 1000). Units and buildings are rows in the per-unit arrays,
## ascending by id (a counter from 1, never reused; removal and insert_row keep the order), so an
## id is found by binary search. The view and input read
## a World and never write to it. Every array and scalar is declared here and listed in one shape
## list; the state hash (ADR 0007 section 8) walks those lists. The hash is WorldHash, the loader
## WorldLoad (P70c, P246a) and the row writers WorldRows; the methods naming them are wrappers.

enum Order { IDLE = 0, ATTACK_MOVE = 1, MOVE = 2, ATTACK = 3 }
enum Armour { INFANTRY = 0, LIGHT = 1, HEAVY = 2, BUILDING = 3 }
## AIR (ADR 0036 section 2) has no terrain cost: its plane of `move_cost` is open.
enum MoveClass { FOOT = 0, WHEELED = 1, TRACKED = 2, AIR = 3 }
## The layer bits of `type_layer_bit` and `weapon_targets` (ADR 0036 sections 3 and 5): a weapon may
## hit a row when `weapon_targets & type_layer_bit` is not 0.
enum Layer { GROUND = 1, AIR = 2, LOW_AIR = 4 }
## The kinds of `events` (ADR 0007 section 10). STRIKE (ADR 0027 section 7) is `[5, building id, x,
## y, Strike.Kind, owner, landing tick or 0, 0]`, written by an accepted SUPERWEAPON. ITEM (ADR
## 0056 section 7) is `[9, item index, x, y, MissionItemDef.State, holder id or 0, found bits, 0]`,
## written when a mission item is found, picked up, dropped or delivered. CLAIMED (ADR 0056 section
## 8, P724c) is a SPAWNED record's layout, `[12, id, x, y, type index, new owner, 0, 0]`, written
## when a claimed row comes back for its new owner: no spawn, so no unit-ready cue or exit puff.
enum Event {
	SPAWNED = 1,
	DIED = 2,
	SHOT = 3,
	IMPACT = 4,
	STRIKE = 5,
	UNLOADED = 6,
	MINE_BLAST = 7,
	REPAIRED = 8,
	ITEM = 9,
	DEPLOYED = 10,
	DEPLOY_REFUSED = 11,
	CLAIMED = 12,
	CRUSHED = 13,
}
enum NavMode { NONE = 0, DIRECT = 1, FIELD = 2, HOLD = 3, CHASE = 4 }
## The production tabs (ADR 0017 section 3, ADR 0036 section 2): a queue, a rally point and a
## buildable type's `tab`. FLIGHT is the airfield's and RESEARCH the engineering centre's.
enum Tab { STRUCTURES = 0, INFANTRY = 1, VEHICLES = 2, FLIGHT = 3, RESEARCH = 4 }
## What a harvester takes and what an ore cell holds (ADR 0061 section 1).
enum HarvestKind { FOSSIL = 0, LITHIUM = 1 }
## What a harvester is doing (ADR 0018 section 3); IDLE is under the player's control.
enum HarvestMode { IDLE = 0, SEEK = 1, MINE = 2, RETURN = 3, UNLOAD = 4 }
## The indexes of `stats`: flow cells settled, line checks, separation pairs tested, targeting
## candidates tested, fog cells stamped, projectile steps, rows moved by a compaction, ore cells
## looked at, exit cells walked and last-seen checks (ADR 0017 section 3) and the rows `Repair.run`
## scanned, the rows `Mines.run` looked up and the lays refused (ADR 0037 section 13), and the rows
## a splash tested (ADR 0064) and the rows a crusher looked at (ADR 0070). The native kernels check
## `stats` against this size (`STAT_COUNT` in bind/world_access.h).
enum Stat {
	FLOW_CELLS = 0,
	LINE_CHECKS = 1,
	SEP_PAIRS = 2,
	TARGET_CANDIDATES = 3,
	FOG_CELLS = 4,
	PROJ_STEPS = 5,
	ROWS_COMPACTED = 6,
	ORE_SCANNED = 7,
	EXIT_SCANNED = 8,
	MEMORY_CHECKS = 9,
	REPAIR_CHECKS = 10,
	MINE_CHECKS = 11,
	MINES_REFUSED = 12,
	SPLASH_CHECKS = 13,
	CRUSH_CHECKS = 14,
}

## Same value as Sim.MILLI_PER_TILE, which P3 adds. World cannot read it from Sim (Sim reads World).
const MILLI_PER_TILE: int = 1000
const TILE_CENTRE: int = 500
## Ints per record in `events`.
const EVENT_STRIDE: int = 8
## The production tabs: the second index of the per-tab arrays is `player * TABS + tab`.
const TABS: int = 5
## The move classes with a terrain cost (`TerrainDef.cost`, `terrain_cost`, ADR 0036 section 4):
## every loop over terrain costs ends here. The AIR plane of `move_cost` is GRASS_COST everywhere.
const GROUND_CLASSES: int = 3
## Most upgrades in a match: `upgrades` holds one bit per `upgrade_ids` entry in an int32; 30 keeps
## the sign bit clear and every `1 << index` safe.
const UPGRADES_MAX: int = 30
## The layout version of the hashed state. 2: fog.visible left the hash, because the rows it is
## derived from stay in it (ADR 0016). 3: Phase 3's state joined it (ADR 0017 section 7): four row
## columns, the sections players, ore and ghosts, and the scalars match_end_tick and winner. 4: the
## strike state joined it (ADR 0023 section 10): two row columns and three player arrays. 5: the
## construction work left joined it (ADR 0026): the row column `build_left`. 6: the air and tech
## state joined it (ADR 0036 section 3): the row column `ammo`, three player arrays, and `TABS` 5.
## 7: the carriers' state joined it (ADR 0036 sections 3 and 8): `carry_mode`, the passenger table;
## then ADR 0037's (P286): `stance`, the mines and their records (still 7: never shipped).
## 8: the height level per cell joined the map digest (ADR 0055 section 1, P681, exception 27), and
## the standard terrain set grew by `bridge` and `house`. 9: the drive-out's row columns
## `exit_left` and `exit_dir` joined it (ADR 0060 section 2, P791, exceptions 10 and 32). 10: the
## mission state joined it (ADR 0056 section 9, P701, exceptions 10 and 29): the section `mission`,
## all empty without a mission but `mission_allowed`. 11: the deploy state joined it (ADR 0063
## section 12, P852, exceptions 10 and 34): the row column `deploy_cell` and the type tables
## `type_deploys_to`, `type_deploy_ticks` and `type_owned_max`. 12: the field yield's row columns
## `field_best`, `field_stall` and `field_near` joined it (P697f). 13: the line-check stagger joined
## it (row 125, ADR 0008 note 2026-12-09): the row column `stagger` and the player array `spawned`.
const STATE_FORMAT: int = 13
## The hash sections that are not a ROW_ARRAYS column: header, map, projectiles, fog, players, ore,
## ghosts, passengers, mines and mission.
const HASH_OTHER_SECTIONS: int = 10

## What prepare() fills a type table with for a type that has no entry: it cannot fire, sees only
## its own tile and counts as tracked. Not balance numbers.
const TYPE_PAD_MAX_HP: int = 1
const TYPE_PAD_ARMOUR: int = Armour.INFANTRY
const TYPE_PAD_MOVE_CLASS: int = MoveClass.TRACKED
const TYPE_PAD_SIGHT: int = 0
const TYPE_PAD_ACQUIRE: int = 0
const TYPE_PAD_WEAPON: int = -1
## A padded type is a ground row (layer bit GROUND).
const TYPE_PAD_LAYER: int = Layer.GROUND
## A padded type has no repair role; its period is UnitDef's default (1), so no division by 0.
const TYPE_PAD_REPAIR_PERIOD: int = 1
## A hand-built weapon (no mask named) hits the ground only, as WeaponDef's default does.
const WEAPON_PAD_TARGETS: int = Layer.GROUND
## For the four Phase 1 tables (speed, radius, selection radius, spacing), and for the Phase 3
## tables whose pad is 0: footprint, cost, build ticks, power, cargo capacity, dock and exit.
const TYPE_PAD_V0: int = 0
## For the Phase 3 tables whose "none" is -1: tab, requirement, produced tab, free unit, faction and
## strike weapon.
const TYPE_PAD_NONE: int = -1
## The cost of open grass for every class, 10 = normal ground (ADR 0008 section 1); equals the
## default TerrainDef.cost (a test pins it). A constant because prepare() may run in the tick,
## which reads no Resource.
const GRASS_COST: int = 10
## The id of open grass, the one terrain of a map without a MapDef (pinned to the first terrain of
## data/terrain/standard.tres).
const GRASS_ID: StringName = &"grass"
## Whether open grass is buildable (1) or not (0); the `buildable` flag of that first terrain.
const GRASS_BUILDABLE: int = 1
## The id of the ore terrain (ADR 0018 section 2): WorldLoad lists its cells in `ore_cell`.
const ORE_ID: StringName = &"ore"
## The largest terrain index: `terrain` keeps one byte per cell, so a larger index would be
## stored as another terrain's and drawn as that one (P48).
const TERRAIN_INDEX_MAX: int = 255
## The cell sides of the spatial grids (ADR 0008 section 4, ADR 0009): structural, not balance
## numbers, so not in RulesDef. Targeting reads `target_grid.cell_milli`, never a second 4000.
const SEP_CELL_MILLI: int = MILLI_PER_TILE
const TARGET_CELL_MILLI: int = 4 * MILLI_PER_TILE

# The shape lists (WorldShape, P287a): same contents and order, read-only; the doc blocks are there.
const ROW_ARRAYS: Array[StringName] = WorldShape.ROW_ARRAYS
const TYPE_ARRAYS: Array[StringName] = WorldShape.TYPE_ARRAYS
const PAD_ARRAYS: Array[StringName] = WorldShape.PAD_ARRAYS
const UPGRADE_ARRAYS: Array[StringName] = WorldShape.UPGRADE_ARRAYS
const WEAPON_ARRAYS: Array[StringName] = WorldShape.WEAPON_ARRAYS
const PROJECTILE_ARRAYS: Array[StringName] = WorldShape.PROJECTILE_ARRAYS
const PLAYER_ARRAYS: Array[StringName] = WorldShape.PLAYER_ARRAYS
const PASSENGER_ARRAYS: Array[StringName] = WorldShape.PASSENGER_ARRAYS
const MINE_ARRAYS: Array[StringName] = WorldShape.MINE_ARRAYS
const MINE_SEEN_ARRAYS: Array[StringName] = WorldShape.MINE_SEEN_ARRAYS
const MISSION_ARRAYS: Array[StringName] = WorldShape.MISSION_ARRAYS
const MISSION_DEF_ARRAYS: Array[StringName] = WorldShape.MISSION_DEF_ARRAYS
const MISSION_DEF_SCALARS: Array[StringName] = WorldShape.MISSION_DEF_SCALARS
const ORE_ARRAYS: Array[StringName] = WorldShape.ORE_ARRAYS
const GHOST_ARRAYS: Array[StringName] = WorldShape.GHOST_ARRAYS
const DERIVED_ARRAYS: Array[StringName] = WorldShape.DERIVED_ARRAYS
const MAP_ARRAYS: Array[StringName] = WorldShape.MAP_ARRAYS
const SCRATCH_ARRAYS: Array[StringName] = WorldShape.SCRATCH_ARRAYS
const SETUP_ARRAYS: Array[StringName] = WorldShape.SETUP_ARRAYS
const RUNTIME_ARRAYS: Array[StringName] = WorldShape.RUNTIME_ARRAYS
const HASHED_SCALARS: Array[StringName] = WorldShape.HASHED_SCALARS
const RULE_SCALARS: Array[StringName] = WorldShape.RULE_SCALARS
const UNHASHED_SCALARS: Array[StringName] = WorldShape.UNHASHED_SCALARS
const RESCUE_SCALARS: Array[StringName] = WorldShape.RESCUE_SCALARS
const NON_STATE_MEMBERS: Array[StringName] = WorldShape.NON_STATE_MEMBERS
var tick: int = 0
## Map size in milli-tiles.
var map_w: int = 0
var map_h: int = 0
var next_id: int = 1
## Commands Sim.step rejected (wrong tick, unknown type, no valid unit).
var dropped_commands: int = 0
## Projectile ids start at 1, because projectile id 0 marks a free slot.
var next_projectile_id: int = 1
## Counters since match start: a projectile or a row that did not fit. 0 or more.
var projectile_overflow: int = 0
var spawn_refused: int = 0
## Players are 1..player_count, 0 is neutral.
var player_count: int = 0
## The top of the projectile free stack, 0..max_projectiles.
var proj_free_top: int = 0
## 0 = the match is running; else the tick the ending step produces (`tick + 1`, so an end on the
## first step reads 1, ADR 0018 section 7).
var match_end_tick: int = 0
## The winning player; 0 = none yet, or a draw once `match_end_tick` is set.
var winner: int = 0
## Bumped whenever rows are added or removed, so the view can tell when rows moved.
var rows_version: int = 0
## The sim's random stream (spawn jitter). Never null.
var rng: DetRandom
## The helper objects (ADR 0007 section 2): empty from the start, sized by the first prepare().
## Only `fog` is state (its `explored` bytes; its `visible` counts are derived from the rows); the
## others are derived. Objects sit in no shape list.
var fog: FogGrid = FogGrid.new()
var flow: FlowCache = FlowCache.new()
var sep_grid: SpatialGrid = SpatialGrid.new()
var target_grid: SpatialGrid = SpatialGrid.new()
## ADR 0007 section 2's one bool check. A bool is neither an int nor a Packed*Array, so no shape
## list holds it and the coverage walk skips it. Not hashed: it follows from the helpers.
var prepared: bool = false
## The native kernels (an untyped Object, so no script names the class; null = the GDScript phases)
## and one bit per SimProbe.Phase that runs in them. A phase entry starts with
## `if ((world.native_phases >> SimProbe.Phase.X) & 1) == 1: world.kernels.x(world); return`.
## Neither is hashed (ADR 0013 section 3); callers attach both after prepare().
var kernels: Object = null
var native_phases: int = 0

## Rule ints, copied from RulesDef under the same names by _init(). The sim reads these and never
## the Resource.
var retarget_period_ticks: int = 0
var fog_period_ticks: int = 0
var line_check_period_ticks: int = 0
var flow_cells_per_tick: int = 0
var flow_cache_size: int = 0
var separation_neighbours: int = 0
var separation_scan: int = 0
var separation_idle_share: int = 0
var separation_push_max: int = 0
var separation_coincident_divisor: int = 0
var crush_min_step_milli: int = 0
var crush_scan: int = 0
var stall_ticks: int = 0
var stall_range_spacings: int = 0
var field_stall_tiles: int = 0
var attack_rekey_milli: int = 0
var max_projectiles: int = 0
var max_rows: int = 0
## Phase 3 (ADR 0018 section 9; RulesDef holds the meanings): credits and ore, harvesting, power,
## production, building and the last-seen records.
var start_credits: int = 0
var ore_start: int = 0
var ore_cell_max: int = 0
var ore_regrow_ticks: int = 0
## ADR 0061 section 3. `ore_regrow_units` is the EFFECTIVE gain per regrowth tick; with `ore_start`
## and `ore_cell_max` it is scaled by `ore_mixed_percent` at load when `ore_mixed` is 1.
var ore_mixed_percent: int = 0
var ore_regrow_units: int = 0
var credits_per_ore: int = 0
var harvest_ticks_per_ore: int = 0
var unload_ticks_per_ore: int = 0
var harvest_reach_milli: int = 0
var dock_reach_milli: int = 0
var harvest_retry_ticks: int = 0
var harvest_resume_ticks: int = 0
var harvest_pick_milli: int = 0
var low_power_percent: int = 0
var queue_slots: int = 0
var build_reach_tiles: int = 0
var unit_cap: int = 0
var building_cap: int = 0
var ghost_cap: int = 0
## Place-first construction (ADR 0026 section 1): a site's starting hit points and the share of its
## price a cancel refunds, both in percent, and how many sites a player builds at once.
var construct_start_hp_percent: int = 0
var construct_refund_percent: int = 0
var construction_sites_max: int = 0
## Building sale and repair (ADR 0037 sections 3 and 4): the share of its price a sale pays at full
## health, the hit points a mending building gains per step, the steps' period in ticks and the
## share of the price of the hit points gained that a step costs. A hand-built World takes the
## RulesDef defaults (`World._init`), which are inert: no refund and no mend.
var sell_refund_percent: int = 0
var mend_hp: int = 0
var mend_period_ticks: int = 0
var mend_cost_percent: int = 0
## Carriers: the passenger table size, the boarding reach (milli-tiles), the unload radius (tiles).
var passenger_cap: int = 0
var load_reach_milli: int = 0
var unload_reach_tiles: int = 0
## Mines (ADR 0037 section 8): the per-player cap, the lay, arm and sweep ticks and the record cap.
var mine_cap: int = 0
var mine_lay_ticks: int = 0
var mine_arm_ticks: int = 0
var sweep_ticks: int = 0
var mine_known_cap: int = 0
## The most a match setup adds to one player's start credits (RulesDef.bonus_credits_max).
var bonus_credits_max: int = 0
## 1 = a blacked-out building gives no sight (RulesDef.blackout_sight_cut; FogUpdate, ADR 0047).
var blackout_sight_cut: int = 0
## Relief rules (ADR 0055 sections 2 and 6; RulesDef): the ramp clearance Placement keeps, and the
## ramp width and length MapRelief.validate accepts at load.
var ramp_clearance_tiles: int = 0
## How far a ground unit on low ground sees up, in tiles (RulesDef.sight_up_tiles; FogGrid.stamp).
var sight_up_tiles: int = 0
var ramp_width_min: int = 0
var ramp_width_max: int = 0
var ramp_length_max: int = 0
var ramp_corner_depth_min: int = 0
## The least gap, in empty tiles, between two fields of different harvest kinds on a map
## (RulesDef.ore_kind_gap_tiles, ADR 0061 section 2 as amended 2026-12-01). The sim does not read
## it; the fixed-map data test and the generator's check do.
var ore_kind_gap_tiles: int = 0
## ADR 0060 section 2 (P792): the gate wait of a factory with a door, and the bound of a drive-out.
var exit_wait_ticks: int = 0
var exit_max_ticks: int = 0
## ADR 0064 section 2 (ECO1s2): the share of a shell's hit its splash deals, 0 = off.
var splash_percent: int = 0

## Per type. The index is the order of first appearance in the scenario's spawns, then its roster.
## The ranges named on these tables and the weapon tables hold for data that passes test_defs_data;
## from_scenario copies the values and clamps only max hp.
var type_ids: Array[StringName] = []
var type_speed: PackedInt32Array = PackedInt32Array()
var type_radius: PackedInt32Array = PackedInt32Array()
var type_selection_radius: PackedInt32Array = PackedInt32Array()
var type_spacing: PackedInt32Array = PackedInt32Array()
## At least 1.
var type_max_hp: PackedInt32Array = PackedInt32Array()
## A World.Armour.
var type_armour: PackedInt32Array = PackedInt32Array()
## A World.MoveClass.
var type_move_class: PackedInt32Array = PackedInt32Array()
## Sight and acquire range in milli-tiles, 0 or more.
var type_sight: PackedInt32Array = PackedInt32Array()
var type_acquire: PackedInt32Array = PackedInt32Array()
## -1 = unarmed, else a weapon index.
var type_weapon: PackedInt32Array = PackedInt32Array()
## The display name, or the capitalised type id when the definition has none.
var type_names: PackedStringArray = PackedStringArray()
## Phase 3 (ADR 0017 section 3). A building type has a footprint in tiles (`type_foot_w` and
## `type_foot_h` above 0, at most 3), a mobile type has 0 and 0.
var type_foot_w: PackedInt32Array = PackedInt32Array()
var type_foot_h: PackedInt32Array = PackedInt32Array()
## Credits, and ticks to build at 15 Hz; 0 for a type that is not buildable.
var type_cost: PackedInt32Array = PackedInt32Array()
var type_build_ticks: PackedInt32Array = PackedInt32Array()
## The tab whose queue builds the type (a Tab), -1 = not buildable.
var type_tab: PackedInt32Array = PackedInt32Array()
## The type index that must be owned before this one is queued, -1 = none.
var type_requires: PackedInt32Array = PackedInt32Array()
## The tab a building lets its owner queue (a Tab), -1 = none.
var type_produces: PackedInt32Array = PackedInt32Array()
## Power made (above 0) or used (below 0) by a building.
var type_power: PackedInt32Array = PackedInt32Array()
## A harvester's cargo capacity in credits, 0 = not a harvester.
var type_harvest: PackedInt32Array = PackedInt32Array()
## The `HarvestKind` a type takes (`UnitDef.harvest_kind`; 0 for a type that does not harvest).
var type_harvest_kind: PackedInt32Array = PackedInt32Array()
## The type index of the unit that comes with a placed building, -1 = none.
var type_free_unit: PackedInt32Array = PackedInt32Array()
## Tile offsets from a building's origin tile: where a harvester unloads and where a unit appears.
var type_dock_x: PackedInt32Array = PackedInt32Array()
var type_dock_y: PackedInt32Array = PackedInt32Array()
var type_exit_x: PackedInt32Array = PackedInt32Array()
var type_exit_y: PackedInt32Array = PackedInt32Array()
## 1 when the exit keeps to the SOUTH and EAST walls (`BuildingDef.exit_front_walls`, row 240), else
## 0. Read by `Buildings.exit_side`.
var type_exit_front: PackedInt32Array = PackedInt32Array()
var faction_ids: Array[StringName] = []  # In order of first appearance in the unit types.
var type_faction: PackedInt32Array = PackedInt32Array()  # An index into faction_ids, -1 = none.
## The strike columns (ADR 0023 section 10), from BuildingDef's strike exports; 0 for a type that is
## no strike building: the kind (0 none, 1 rupture, 2 blackout), the ticks to charge, the radius in
## milli-tiles, the rupture's delay and the blackout's length in ticks, and the rupture's weapon
## (an index into the weapon tables, -1 = none).
var type_strike_kind: PackedInt32Array = PackedInt32Array()
var type_charge_ticks: PackedInt32Array = PackedInt32Array()
var type_strike_radius: PackedInt32Array = PackedInt32Array()
var type_strike_delay: PackedInt32Array = PackedInt32Array()
var type_strike_ticks: PackedInt32Array = PackedInt32Array()
var type_strike_weapon: PackedInt32Array = PackedInt32Array()
## The air and repair columns (ADR 0036 sections 2 and 3), from UnitDef and BuildingDef. The layer
## bit is derived at load: GROUND (a land unit or a building), AIR, or LOW_AIR for a low-flying air
## row. `type_ammo` 0 = no limit, and a row starts with that many shots in `ammo`;
## `type_rearm_ticks` refills it from 0; `type_pads` pads from `type_pad_first` in PAD_ARRAYS;
## `type_upgrade` is the upgrade a research item gives, -1 for every other type. The repair role:
## the move-class mask it serves (0 = none), the hit points per period, the period, the share of
## the unit's cost a full repair costs, the reach, the rows served per turn and the seek reach of
## a mobile holder.
var type_layer_bit: PackedInt32Array = PackedInt32Array()
var type_ammo: PackedInt32Array = PackedInt32Array()
var type_rearm_ticks: PackedInt32Array = PackedInt32Array()
var type_pads: PackedInt32Array = PackedInt32Array()
var type_pad_first: PackedInt32Array = PackedInt32Array()
var type_upgrade: PackedInt32Array = PackedInt32Array()
var type_repair_classes: PackedInt32Array = PackedInt32Array()
var type_repair_hp: PackedInt32Array = PackedInt32Array()
var type_repair_period: PackedInt32Array = PackedInt32Array()
var type_repair_cost_percent: PackedInt32Array = PackedInt32Array()
var type_repair_reach: PackedInt32Array = PackedInt32Array()
var type_repair_slots: PackedInt32Array = PackedInt32Array()
var type_repair_seek: PackedInt32Array = PackedInt32Array()
## The carrier role (ADR 0036 section 2): squads held (0 = none), the move-class mask aboard.
var type_carry_slots: PackedInt32Array = PackedInt32Array()
var type_carry_classes: PackedInt32Array = PackedInt32Array()
## The ground support (ADR 0037 sections 7 and 8): the percent of hp passengers leave a dead carrier
## with, the mine weapon index (-1 = none), its price, the mine-aware flag and the detect reach.
var type_carry_eject_percent: PackedInt32Array = PackedInt32Array()
var type_mine_weapon: PackedInt32Array = PackedInt32Array()
var type_mine_cost: PackedInt32Array = PackedInt32Array()
var type_mine_aware: PackedInt32Array = PackedInt32Array()
var type_detect_milli: PackedInt32Array = PackedInt32Array()
## Tread contact (ADR 0070): hp per tick a crusher takes from a touched victim (0 = none), and 1 for
## a crushable type.
var type_crush_damage: PackedInt32Array = PackedInt32Array()
var type_crushable: PackedInt32Array = PackedInt32Array()
## 1 for a radar building (`BuildingDef.radar`, ADR 0047 section 3), else 0. Read by `Radar`.
var type_radar: PackedInt32Array = PackedInt32Array()
## How far behind the exit tile's centre a building's door plane lies, in milli-tiles
## (`BuildingDef.door_depth_milli`, ADR 0060 section 2); 0 = no drive-out. Used by ProductionSpawn.
var type_door_depth: PackedInt32Array = PackedInt32Array()
## The depth for a building facing EAST or WEST (`BuildingDef.door_depth_e_milli`); 0 = use
## `type_door_depth`. Read by `ProductionSpawn.door_depth`.
var type_door_depth_e: PackedInt32Array = PackedInt32Array()
## The deploy tables (ADR 0063 section 1, `UnitDef`): the type a vehicle becomes (-1 = none), the
## set-up time in ticks and how many of the type a player may own, queued ones counted (0 = no
## limit). Read by `Deploy` (P854, P855) and the victory rule (P856).
var type_deploys_to: PackedInt32Array = PackedInt32Array()
var type_deploy_ticks: PackedInt32Array = PackedInt32Array()
var type_owned_max: PackedInt32Array = PackedInt32Array()
var pad_offset_x: PackedInt32Array = PackedInt32Array()
var pad_offset_y: PackedInt32Array = PackedInt32Array()
## Per upgrade, in the order of the listed factions' `upgrades` (at most UPGRADES_MAX): the id, the
## stat (`UpgradeDef.Stat`), the value (a percent, or shots for AMMO) and the types it changes.
var upgrade_ids: Array[StringName] = []
var upgrade_stat: PackedInt32Array = PackedInt32Array()
var upgrade_value: PackedInt32Array = PackedInt32Array()
var upgrade_type_first: PackedInt32Array = PackedInt32Array()
var upgrade_type_count: PackedInt32Array = PackedInt32Array()
var upgrade_types: PackedInt32Array = PackedInt32Array()

## Per weapon, in the order of first appearance in the unit types. The index is `type_weapon`.
var weapon_ids: Array[StringName] = []
## Milli-tiles, 0 or more. A squared range is made in int64 and never stored.
var weapon_range: PackedInt32Array = PackedInt32Array()
var weapon_min_range: PackedInt32Array = PackedInt32Array()
## At least 1. Damage times a percent is made in int64 and never stored.
var weapon_damage: PackedInt32Array = PackedInt32Array()
## Ticks, at least 1.
var weapon_cooldown: PackedInt32Array = PackedInt32Array()
## Milli-tiles per tick, 0 = hitscan.
var weapon_projectile_speed: PackedInt32Array = PackedInt32Array()
## Percents 0..200, four per weapon: entry `weapon * 4 + Armour`.
var weapon_vs_armour: PackedInt32Array = PackedInt32Array()
## The layers a weapon may hit (a Layer mask, 1..7), one per weapon.
var weapon_targets: PackedInt32Array = PackedInt32Array()
## Milli-tiles: a mine weapon's blast radius, or a shell gun's splash radius (ADR 0064; read with
## `splash_percent`).
var weapon_blast_milli: PackedInt32Array = PackedInt32Array()

## The tile grid. Columns and rows are tiles, 0 until a map is loaded or prepare() derives open
## grass, at most 64 in Phase 2.
var map_cols: int = 0
var map_rows: int = 0
## Bumped by every passability change, 0 or more.
var map_version: int = 0
## Per terrain, in the order of the scenario's terrain set (GRASS_ID alone for open grass).
var terrain_ids: Array[StringName] = []
## Per cell (`(y / 1000) * map_cols + x / 1000`): an index into terrain_ids, 0..255.
var terrain: PackedByteArray = PackedByteArray()
## Entry `class * cells + cell`, 4 classes (the AIR plane is GRASS_COST everywhere, ADR 0036 section
## 4): 0 = blocked, 10 = normal, up to 40 (ADR 0008).
var move_cost: PackedByteArray = PackedByteArray()
## Entry `terrain * GROUND_CLASSES + class` for each terrain index: the numbers move_cost holds, 0 =
## blocked, up to 40 (MapDef.validate keeps them in 0..40). Open grass has the one terrain 0. Only
## from_scenario and prepare() write it, so it is constant during a match.
var terrain_cost: PackedByteArray = PackedByteArray()
## Entry `terrain`: 1 if a building may stand on that terrain (TerrainDef.buildable), else 0. Only
## from_scenario and prepare() write it, so it is constant during a match.
var terrain_buildable: PackedByteArray = PackedByteArray()
## Per cell: the height level (ADR 0055 section 1), `MapRelief.LOW`, `RAMP`, `HIGH` or `CLIFF`. All
## LOW on a flat map. Derived at load from `MapDef.heights` (a high cell with a low cell among its 8
## neighbours is a CLIFF) and constant during a match; a CLIFF cell has move cost 0 for every ground
## class, also after `set_terrain`.
var height: PackedByteArray = PackedByteArray()
## The map's symmetry (`MapRelief.SYM_HALF_TURN` or `SYM_TRANSPOSE`, ADR 0055 section 8), copied
## from `MapDef.symmetry` for `PlayerView` and for the second anti-diagonal tie of
## `Buildings.facing` (P684). Static map data of the scenario, not in the state hash.
var map_symmetry: int = 0
## The cells of the ore terrain (`ORE_ID`), ascending, listed at load. `set_terrain` does not touch
## it: a cell is an ore cell for the whole match.
var ore_cell: PackedInt32Array = PackedInt32Array()
## The `HarvestKind` of each `ore_cell` entry, derived at load by `WorldLoad.derive_ore_kinds` (ADR
## 0061 section 2, as amended 2026-12-01: one kind per field, the nearest anchored player's). A pure
## function of the map, the tick-0 rows, the registered factions and `type_harvest_kind`, so it is
## in no hash.
var ore_kind: PackedByteArray = PackedByteArray()
## 1 when the match holds two harvest kinds (a cross match) and a player of a kind has a row to
## anchor its fields, else 0 (a mirror match, a scenario that lists no faction, or no anchor). With
## 0 the sim ignores `ore_kind`. Derived with it, in no hash.
var ore_mixed: int = 0

## Per unit, ascending by id.
var unit_id: PackedInt32Array = PackedInt32Array()
var owner: PackedInt32Array = PackedInt32Array()
var type_index: PackedInt32Array = PackedInt32Array()
var pos_x: PackedInt32Array = PackedInt32Array()
var pos_y: PackedInt32Array = PackedInt32Array()
var goal_x: PackedInt32Array = PackedInt32Array()
var goal_y: PackedInt32Array = PackedInt32Array()
## The cell of the group target of a MOVE or ATTACK_MOVE order (Formation's centre), the key of the
## field its units share; -1 = none (the unit's own goal tile, every ATTACK, every idle unit).
var group_cell: PackedInt32Array = PackedInt32Array()
var order: PackedInt32Array = PackedInt32Array()
## At most the type's max hp. It may go below 0 by the hits of one tick (every shooter hits a unit
## that an earlier shooter has already brought to 0, so one hit per shooter, ADR 0009 section 4).
var hp: PackedInt32Array = PackedInt32Array()
## Unit ids, 0 = none.
var order_target: PackedInt32Array = PackedInt32Array()
var target: PackedInt32Array = PackedInt32Array()
## Ticks until the weapon can fire again, 0..the weapon's cooldown_ticks.
var cooldown: PackedInt32Array = PackedInt32Array()
## A World.NavMode.
var nav_mode: PackedInt32Array = PackedInt32Array()
## A flow cache slot, -1 = none.
var field: PackedInt32Array = PackedInt32Array()
## Cells, -1 = none yet.
var nav_cell: PackedInt32Array = PackedInt32Array()
## A cell, -1 = none yet, -2 = looked up and none (Movement.NO_NEXT).
var nav_next: PackedInt32Array = PackedInt32Array()
## A plain distance in milli, 0..0x3FFFFFFF.
var best_dist: PackedInt32Array = PackedInt32Array()
## 0..stall_ticks.
var stall: PackedInt32Array = PackedInt32Array()
## The field yield (P697f, ADR 0008 section 2's note): the lowest field cost of a cell the unit
## entered on its present field (0x3FFFFFFF = FlowField.UNREACHED, none yet), and the ticks since it
## last went lower, which run past the yield limit through the yield window. Both start again
## whenever the unit's field slot changes.
var field_best: PackedInt32Array = PackedInt32Array()
var field_stall: PackedInt32Array = PackedInt32Array()
var field_near: PackedInt32Array = PackedInt32Array()
## The unit's ordinal among its owner's spawns (`spawned[owner]` at its spawn): the key of its
## line-check turn, `(tick + stagger) % line_check_period_ticks`, so that every seat has the same
## phases whatever the global ids are (ADR 0008 note 2026-12-09). Never changes after the spawn.
var stagger: PackedInt32Array = PackedInt32Array()
## The cell last stamped into the fog, -1 = not stamped.
var fog_cell: PackedInt32Array = PackedInt32Array()
## A HarvestMode (IDLE for every row until the harvest rows), the cargo in credits, the index into
## `ore_cell` of the cell the row works (-1 = none) and the id of the refinery it returns to
## (0 = none). All start at those values, and a row that is no harvester keeps them.
var harvest_mode: PackedInt32Array = PackedInt32Array()
var cargo: PackedInt32Array = PackedInt32Array()
var harvest_slot: PackedInt32Array = PackedInt32Array()
var home: PackedInt32Array = PackedInt32Array()
## The tick a strike building may fire (0 for every other row) and the tick a blacked-out building
## comes back (0 = on), ADR 0023 section 10. Strike writes them (P110, P111).
var ready_tick: PackedInt32Array = PackedInt32Array()
var offline_until: PackedInt32Array = PackedInt32Array()
## The construction work left, in hundredths of a tick (`Production.PROGRESS_PER_TICK` a tick): 0 =
## complete, above 0 = a site, -1 = cancelled until REMOVE; Production writes it (ADR 0026 s. 1, 6).
var build_left: PackedInt32Array = PackedInt32Array()
## Shots left of a row whose type has `type_ammo` above 0 (ADR 0036 section 6); 0 for every other.
var ammo: PackedInt32Array = PackedInt32Array()
## 0 = none, 1 = a carrier that unloads on arrival (ADR 0036 section 8); 0 for every other row.
var carry_mode: PackedInt32Array = PackedInt32Array()
## 0 = normal, 1 = hold position (ADR 0037 section 15); 0 at spawn.
var stance: PackedInt32Array = PackedInt32Array()
## The drive-out (ADR 0060 section 2): on a unit row the steps left before it is out of its
## producer's door (0 = free); on a producer row the gate ticks left before its waiting unit is
## born (0 = the door is shut). 0 at spawn; nothing writes it before P792.
var exit_left: PackedInt32Array = PackedInt32Array()
## The leaving unit's direction, a `Buildings.Facing` (0-3); read only while `exit_left` > 0.
var exit_dir: PackedInt32Array = PackedInt32Array()
## The footprint origin cell + 1 a row in `Deploy.DEPLOYING` is driving to or setting up on
## (ADR 0063 section 2); 0 = none. 0 at spawn; nothing writes it before P854.
var deploy_cell: PackedInt32Array = PackedInt32Array()

## Per player (index 0 = neutral, unused; prepare() sizes them to player_count + 1): the credits
## (start_credits), the tick the defeating step produced (0 = still playing), 1 once the player has
## owned a building that produces a tab, and the result-screen counts.
var credits: PackedInt32Array = PackedInt32Array()
var defeated_tick: PackedInt32Array = PackedInt32Array()
var had_producer: PackedInt32Array = PackedInt32Array()
var stat_built: PackedInt32Array = PackedInt32Array()
var stat_lost_units: PackedInt32Array = PackedInt32Array()
var stat_lost_buildings: PackedInt32Array = PackedInt32Array()
var stat_harvested: PackedInt32Array = PackedInt32Array()
var income_percent: PackedInt32Array = PackedInt32Array()
## Per player: the credits a match setup added to the start (WorldLoad.set_bonus_credits), 0 by
## default. Already inside `credits`; kept so the replay records it.
var bonus_credits: PackedInt32Array = PackedInt32Array()
## The refinery rescue price (plan row 238, `Rescue`): the one player who may place a refinery
## for the credits it has while it owns no refinery and no harvester (0 = nobody; a Skirmish on
## Easy sets the human seat at load), then what that player paid for the rescued refinery (-1 =
## none) and its building id (0 = still in the queue). All three are in RESCUE_SCALARS: in the
## state hash (the seat in `defs_hash` too) only while the seat is set, so a match without one
## hashes as before.
var rescue_seat: int = 0
var rescue_paid: int = -1
var rescue_id: int = 0
## Per player and tab (index `player * TABS + tab`): the items in the queue, the progress of its
## head in hundredths of a tick, and the rally point in milli-tiles (-1 = none).
var queue_count: PackedInt32Array = PackedInt32Array()
var queue_progress: PackedInt32Array = PackedInt32Array()
var rally_x: PackedInt32Array = PackedInt32Array()
var rally_y: PackedInt32Array = PackedInt32Array()
## Per queue slot (index `(player * TABS + tab) * queue_slots + slot`): the queued type index, -1
## for a slot with no item.
var queue_type: PackedInt32Array = PackedInt32Array()
## Per player (index 0 unused): the pending rupture, its point in milli-tiles and the tick it lands,
## 0 = none (ADR 0023 section 10).
var strike_x: PackedInt32Array = PackedInt32Array()
var strike_y: PackedInt32Array = PackedInt32Array()
var strike_tick: PackedInt32Array = PackedInt32Array()
## Per player (index 0 unused): the id of the space centre whose sweep stands (0 = none), the
## sweep's state (0 off, 1 on, 2 paused) and the researched upgrades, one bit per `upgrade_ids`
## entry (ADR 0036 sections 10 and 11).
var reveal_site: PackedInt32Array = PackedInt32Array()
var reveal: PackedInt32Array = PackedInt32Array()
var upgrades: PackedInt32Array = PackedInt32Array()
## Per owner (index 0 is the neutral player; grows to the highest owner a spawn names): the units
## and squads it has spawned so far, which is the next `stagger` it hands out. Never decreases.
var spawned: PackedInt32Array = PackedInt32Array()
## The passenger table (PASSENGER_ARRAYS): per record the carrier id, squad id, type, hp, owner.
var pass_count: int = 0
var pass_carrier: PackedInt32Array = PackedInt32Array()
var pass_id: PackedInt32Array = PackedInt32Array()
var pass_type: PackedInt32Array = PackedInt32Array()
var pass_hp: PackedInt32Array = PackedInt32Array()
var pass_owner: PackedInt32Array = PackedInt32Array()
## The mine table and the records (MINE_ARRAYS, MINE_SEEN_ARRAYS); ids come from next_mine_id.
var next_mine_id: int = 1
var mine_count: int = 0
var mine_id: PackedInt32Array = PackedInt32Array()
var mine_owner: PackedInt32Array = PackedInt32Array()
var mine_cell: PackedInt32Array = PackedInt32Array()
var mine_weapon: PackedInt32Array = PackedInt32Array()
var mine_armed_tick: PackedInt32Array = PackedInt32Array()
var mine_seen_id: PackedInt32Array = PackedInt32Array()
var mine_seen_owner: PackedInt32Array = PackedInt32Array()
var mine_seen_cell: PackedInt32Array = PackedInt32Array()
var mine_seen_count: PackedInt32Array = PackedInt32Array()
## The ore units left, one per `ore_cell` entry.
var ore_amount: PackedInt32Array = PackedInt32Array()
## The last-seen building records, `ghost_cap` per player (see GHOST_ARRAYS), and the live count per
## player.
var ghost_id: PackedInt32Array = PackedInt32Array()
var ghost_type: PackedInt32Array = PackedInt32Array()
var ghost_owner: PackedInt32Array = PackedInt32Array()
var ghost_cell: PackedInt32Array = PackedInt32Array()
var ghost_count: PackedInt32Array = PackedInt32Array()
## The mission (ADR 0056 sections 3 to 10; MissionLoad copies it, its enums name the def
## records' fields). Without a mission every table is empty, `mission_period` is 0 and
## `mission_allowed` is all 1. Defs (MISSION_DEF_ARRAYS and _SCALARS, in `defs_hash`): the check
## period (0 = no mission), the mission's local player, the records of the areas, groups,
## objectives (with the flat list of VISIT areas and DELIVER items), triggers, actions and SPAWN
## blocks, the forbidden (player, type) pairs, and from P720-P725 the captive sites, items and
## routes.
var mission_period: int = 0
var mission_player: int = 0
var mission_areas: PackedInt32Array = PackedInt32Array()
var mission_groups: PackedInt32Array = PackedInt32Array()
var mission_objectives: PackedInt32Array = PackedInt32Array()
var mission_obj_list: PackedInt32Array = PackedInt32Array()
var mission_triggers: PackedInt32Array = PackedInt32Array()
var mission_actions: PackedInt32Array = PackedInt32Array()
var mission_spawns: PackedInt32Array = PackedInt32Array()
var mission_forbidden: PackedInt32Array = PackedInt32Array()
var mission_sites: PackedInt32Array = PackedInt32Array()
var mission_items: PackedInt32Array = PackedInt32Array()
var mission_routes: PackedInt32Array = PackedInt32Array()
var mission_route_tiles: PackedInt32Array = PackedInt32Array()
## Hashed (MISSION_ARRAYS, section `mission`): per objective a MissionObjectiveDef.State, its
## progress and start tick; per trigger its fires and last tick; the flags (0 or 1, FLAGS_MAX); per
## group its members so far; per member slot (a group's stretch, ascending) the id (0 = a SPAWN slot
## not filled yet) and a MissionGroupDef.MemberState; the message ring (oldest first, id -1 =
## empty); per player and type 1 = allowed (`player * types + type`). At size 0 until P720-P725:
## per site its freed tick, per item its state, x, y, holder and found bits, the plant and claim
## progress, per route its waypoint index.
var mission_obj_state: PackedInt32Array = PackedInt32Array()
var mission_obj_progress: PackedInt32Array = PackedInt32Array()
var mission_obj_start: PackedInt32Array = PackedInt32Array()
var mission_trig_fires: PackedInt32Array = PackedInt32Array()
var mission_trig_last: PackedInt32Array = PackedInt32Array()
var mission_flags: PackedInt32Array = PackedInt32Array()
var mission_group_size: PackedInt32Array = PackedInt32Array()
var mission_member_id: PackedInt32Array = PackedInt32Array()
var mission_member_state: PackedInt32Array = PackedInt32Array()
var mission_msg_id: PackedInt32Array = PackedInt32Array()
var mission_msg_tick: PackedInt32Array = PackedInt32Array()
var mission_allowed: PackedByteArray = PackedByteArray()
var mission_site_freed: PackedInt32Array = PackedInt32Array()
var mission_item_state: PackedInt32Array = PackedInt32Array()
var mission_item_x: PackedInt32Array = PackedInt32Array()
var mission_item_y: PackedInt32Array = PackedInt32Array()
var mission_item_holder: PackedInt32Array = PackedInt32Array()
var mission_item_found: PackedInt32Array = PackedInt32Array()
var mission_plant_progress: PackedInt32Array = PackedInt32Array()
var mission_claim_progress: PackedInt32Array = PackedInt32Array()
var mission_route_index: PackedInt32Array = PackedInt32Array()
## Derived per check (DERIVED_ARRAYS): the rows per area and player (`area * players + player`).
var mission_area_count: PackedInt32Array = PackedInt32Array()
## Scratch (RUNTIME_ARRAYS, P724): the claimed rows between their removal and re-insert, empty
## between ticks.
var mission_claim_id: PackedInt32Array = PackedInt32Array()
var mission_claim_type: PackedInt32Array = PackedInt32Array()
var mission_claim_hp: PackedInt32Array = PackedInt32Array()
var mission_claim_x: PackedInt32Array = PackedInt32Array()
var mission_claim_y: PackedInt32Array = PackedInt32Array()
## Derived from the rows (ADR 0016), never hashed: the power made and used per player, and the
## ascending rows of the buildings and of the harvesters.
var power_made: PackedInt32Array = PackedInt32Array()
var power_used: PackedInt32Array = PackedInt32Array()
var building_rows: PackedInt32Array = PackedInt32Array()
var harvester_rows: PackedInt32Array = PackedInt32Array()
var air_rows: PackedInt32Array = PackedInt32Array()
var repair_rows: PackedInt32Array = PackedInt32Array()  # Role, no pads (ADR 0037 section 5).
## Per entry of `repair_rows`: the row's rank among its owner's repairers, in row order (row 144),
## the key of its repair turn, so each seat's repairers act on the same ticks whatever the other
## seats' rows are.
var repair_rank: PackedInt32Array = PackedInt32Array()
## The airfields (P893f): the ascending rows of a type with a footprint and pads, whatever their
## state, rebuilt with the other lists. `pad_at[row]` is the index in `pad_xy` of row's first pad
## point (-1: not in `field_rows`); `pad_xy` holds each listed row's pad centres in milli, x then y
## per pad (`Air.pad_point`, cached: a building never moves and its facing follows its position).
var field_rows: PackedInt32Array = PackedInt32Array()
var pad_at: PackedInt32Array = PackedInt32Array()
var pad_xy: PackedInt32Array = PackedInt32Array()
## `Air.run`'s per-tick scratch, kept with the derived lists rather than in RUNTIME_ARRAYS (whose
## tail the mission's claim scratch owns): per entry of `air_rows`, the airfield row its first pass
## found (-1: none). Rewritten by each `Air.run` before it is read; never read across ticks.
var air_field: PackedInt32Array = PackedInt32Array()
## The researched upgrades' modifiers (`Upgrades.rebuild`): damage percents per player and weapon
## (`mod_dealt`) or type (`mod_taken`), and extra ammo per player and type (`mod_ammo`).
var mod_dealt: PackedInt32Array = PackedInt32Array()
var mod_taken: PackedInt32Array = PackedInt32Array()
var mod_ammo: PackedInt32Array = PackedInt32Array()
## Per map cell: its mine's table index + 1, 0 = none (set and cleared sparsely, never filled).
var mine_at: PackedInt32Array = PackedInt32Array()

## Projectile slots, max_projectiles entries each. Valid while proj_id is not 0.
## Ids come from next_projectile_id.
var proj_id: PackedInt32Array = PackedInt32Array()
## 1..player_count.
var proj_owner: PackedInt32Array = PackedInt32Array()
## A weapon index.
var proj_weapon: PackedInt32Array = PackedInt32Array()
## A unit id, 0 = none.
var proj_target: PackedInt32Array = PackedInt32Array()
## Milli-tiles inside the map: 0..map_w - 1 and 0..map_h - 1.
var proj_x: PackedInt32Array = PackedInt32Array()
var proj_y: PackedInt32Array = PackedInt32Array()
var proj_aim_x: PackedInt32Array = PackedInt32Array()
var proj_aim_y: PackedInt32Array = PackedInt32Array()
## Ticks to impact: at most max(1, ceil(longest weapon range / slowest projectile speed)),
## 17 with the shipped data, because shots fire only within range.
var proj_ticks: PackedInt32Array = PackedInt32Array()
## Free slot indices 0..max_projectiles - 1, valid below proj_free_top. Filled in descending
## order, so slot 0 is taken first.
var proj_free: PackedInt32Array = PackedInt32Array()

## Per row, max_rows entries, milli-tiles per tick. The intent is -speed..speed (the fastest
## type), the push -separation_push_max..separation_push_max.
var intent_x: PackedInt32Array = PackedInt32Array()
var intent_y: PackedInt32Array = PackedInt32Array()
var push_x: PackedInt32Array = PackedInt32Array()
var push_y: PackedInt32Array = PackedInt32Array()

## Records of EVENT_STRIDE ints for the last tick. Rewritten every tick and not state.
var events: PackedInt32Array = PackedInt32Array()
## This tick's work counts, indexed by Stat. Cleared every tick, each 0 or more and far below the
## int32 limit (one tick's work).
var stats: PackedInt32Array = PackedInt32Array()

## The cache of the map digest (the "map" section of the hash), valid while `_map_digest_version`
## equals `map_version`. Derived, so unhashed; WorldHash.map_digest() fills it.
var _map_digest: int = 0
var _map_digest_version: int = -1
## The `rows_version` the derived row lists were last rebuilt at (-1: never); unhashed like them.
var _lists_version: int = -1


## The rule ints start at the RulesDef script defaults, so a hand-built world is a valid world.
func _init() -> void:
	WorldLoad.copy_rules(self, RulesDef.new())
	rng = DetRandom.create(0, DetRandom.STREAM_SIM)


## Reads the scenario once and returns a prepared world (WorldLoad.from_scenario has the rule); a
## null scenario gives an empty one, a null `rng` keeps the default stream.
@warning_ignore("shadowed_variable")
static func from_scenario(scenario: ScenarioDef, rng: DetRandom = null) -> World:
	return WorldLoad.from_scenario(scenario, rng)


func unit_count() -> int:
	return unit_id.size()


## The row of unit `id`, or -1 when no unit has that id.
func index_of(id: int) -> int:
	var index: int = unit_id.bsearch(id)
	if index < unit_id.size() and unit_id[index] == id:
		return index
	return -1


## Sizes every table and helper once, idempotent through `prepared` (WorldLoad.prepare_world has
## the rule), so Sim.step calls it every tick. Types, players and sizes are fixed before it.
func prepare() -> void:
	WorldLoad.prepare_world(self)


## The cell holding the point (x, y) in milli-tiles: `row * map_cols + column`. A border point past
## the middle of the map is in the tile before it (`FixedMath.centre_side`, ADR 0033). A point
## outside the map gives the nearest edge cell (negative values divide toward zero and clamp to 0);
## with no map it is 0. The INTEGRATE kernel has a
## C++ twin (core/integrate.cpp, Pass::cell_of): a change here edits both and passes
## tests/sim/native/test_integrate_kernel.gd.
@warning_ignore("integer_division")
func cell_of(x: int, y: int) -> int:
	if map_cols == 0:
		return 0
	var column: int = clampi(
		FixedMath.centre_side(x, map_cols * MILLI_PER_TILE) / MILLI_PER_TILE, 0, map_cols - 1
	)
	var row: int = clampi(
		FixedMath.centre_side(y, map_rows * MILLI_PER_TILE) / MILLI_PER_TILE, 0, map_rows - 1
	)
	return row * map_cols + column


## Whether a unit of `move_class` may stand on `cell`: its cost there is above 0. True while no map
## is loaded, false for a cell or class that does not exist. C++ twin: core/integrate.cpp,
## Pass::is_passable; a rule that blocks a tile beyond the terrain edits both and passes
## tests/sim/native/test_integrate_kernel.gd.
func is_passable(cell: int, move_class: int) -> bool:
	if map_cols == 0:
		return true
	var cells: int = map_cols * map_rows
	if cell < 0 or cell >= cells or move_class < 0 or move_class >= MoveClass.size():
		return false
	return move_cost[move_class * cells + cell] > 0


## Makes `cell` the terrain `terrain_index` and bumps map_version (WorldLoad.set_terrain).
func set_terrain(cell: int, terrain_index: int) -> void:
	WorldLoad.set_terrain(self, cell, terrain_index)


## Appends an idle unit at (x, y) and returns its new id, or 0 when refused (WorldRows.add_unit has
## the rule). The parameters keep the contract's names, so they shadow the arrays of the same name.
@warning_ignore("shadowed_variable")
func add_unit(owner: int, type_index: int, x: int, y: int) -> int:
	return WorldRows.add_unit(self, owner, type_index, x, y)


## Inserts an idle row with an old `id` in id order; its row, or -1 (WorldRows.insert_row).
@warning_ignore("shadowed_variable")
func insert_row(id: int, owner: int, type_index: int, hp: int, x: int, y: int) -> int:
	return WorldRows.insert_row(self, id, owner, type_index, hp, x, y)


## Appends a building with its top-left tile at (origin_col, origin_row); 0 when refused.
@warning_ignore("shadowed_variable")
func add_building(owner: int, type_index: int, origin_col: int, origin_row: int) -> int:
	return Buildings.add(self, owner, type_index, origin_col, origin_row)


## The top-left tile of row `row`'s footprint, from its position and type.
func footprint_origin(row: int) -> Vector2i:
	return Buildings.footprint_origin(self, row)


## Appends the `kind` record (SPAWNED) of row `row` to `events` (ADR 0007 section 10), in place.
func _push_unit_event(kind: int, row: int) -> void:
	WorldRows.push_unit_event(self, kind, row)


## Writes the SPAWNED or DIED record of row `row` at `events[at]`, which is already sized.
func write_unit_event(at: int, kind: int, row: int) -> void:
	WorldRows.write_unit_event(self, at, kind, row)


## Removes every row with hp of 0 or less (`Removal.run` has the rules; ADR 0007 section 3).
func remove_dead() -> void:
	Removal.run(self)


## The state hash (ADR 0007 section 8): SHA-256 over the sections of hash_section_names().
func state_hash() -> int:
	return WorldHash.state_hash(self)


## One digest prefix per section, in hash_section_names() order; for test failure messages only.
func hash_parts() -> PackedInt64Array:
	return WorldHash.hash_parts(self)


## The section names of the hash (WorldHash.hash_section_names has what each one feeds).
static func hash_section_names() -> PackedStringArray:
	return WorldHash.hash_section_names()


## `h` as 16 lower-case hex digits, its 8 bytes least significant first (ADR 0007 section 8).
static func hash_hex(h: int) -> String:
	return WorldHash.hash_hex(h)


## The definitions hash (WorldHash.defs_hash has the rule); call it on a prepared world.
func defs_hash() -> int:
	return WorldHash.defs_hash(self)
