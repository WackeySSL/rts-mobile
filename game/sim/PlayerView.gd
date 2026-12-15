# gdlint: ignore=max-public-methods
class_name PlayerView
extends RefCounted
## One player's legal view of a World (ADR 0020 section 1, plan row P78): what that player may know
## and may ask, in one pure object, so the AI (`game/ai`, which never names the World) and any
## other reader play by the player's rules. `PlayerView.of(world, player)` makes one, once per
## think, inside the tick job (ADR 0020 section 3: on the worker in WORKER, inline in SYNC). It
## reads the World and writes nothing, and keeps no reference to it.
##
## What it gives:
## - `own_mines` and `known_mines` (ADR 0037 section 8): the mines the player laid and found.
## - `own_stance` (ADR 0037 section 15): the stance of each of `own_rows`, in step with it.
## - `own_rows`: the rows with `owner == player`, and `seen_rows`: the rows of any other owner (an
##   enemy, or the neutral 0) whose cell the player's fog shows visible now, the rule of
##   `Targeting.sees` (the cell holding the row, in the player's block of `fog.visible`). Both are
##   ascending World rows, built in one pass over the table. A row is the index the per-row getters
##   take. It is only good for the tick the view was made on (the table compacts when a row dies).
## - Per-row getters. The public columns (`row_id`, `row_owner`, `row_type`, `row_pos`, `row_hp`,
##   `row_build_left`: a seen site is visible state, ADR 0026 section 8) of an own or a seen row;
##   the own columns (`row_order`, `row_target`, `row_home`, `row_ammo_short`, the shots an own
##   aircraft lacks, P251, and `row_mend`, an own building's repair switch, ADR 0037 section 4;
##   `_row_harvest_mode` is private, no game code reads it) of an own row only. Any
##   other row, a row index outside the table and an own column of an enemy row all answer MISSING
##   (`row_pos` as (MISSING, MISSING)), as if the row did not exist. `row_of(id)` is the way back
##   from an id and answers MISSING for an id the player does not see.
## - The player's own state: `credits`; its queues per tab (`queue_count`, `queue_progress`,
##   `queue_type`, `rally_x`, `rally_y`, indexed by tab, and `queue_type` by `tab * queue_slots +
##   slot`, as the World's arrays with the player stripped off) and `structure_ready()`; the
##   power totals `power_made` and `power_used` and `low_power` (`Power.is_low`, as ECONOMY left
##   them).
## - The map as the player knows it: `is_explored(cell)`, and `placement(type_index, col, row)`,
##   which is `Placement.reason` for this player (the answer a PLACE would get now). Placement
##   reads every row, as the sim's PLACE does, so a tile held by a mobile enemy row that the
##   player does not see answers OCCUPIED: the sim would refuse that PLACE too, and a controller
##   that never sends a refused Command needs the same answer. With `lag_ticks` above 0 an unseen
##   enemy unit up to one step outside its disc can make the AI skip a slot the sim would accept: a
##   tiny leak, accepted because the AI only skips a slot.
## - The last-seen records (plan row P77, ADR 0017 section 3): the buildings the player saw and has
##   not seen gone (`LastSeen`), as its own block of the World's ghost arrays with the player
##   stripped off, copied in `of` like the queue slices: `ghost_count` records, record `i` being
##   `ghost_id[i]`, `ghost_type[i]`, `ghost_owner[i]` and `ghost_cell[i]` (the tile that holds the
##   building), in the order the sim keeps them. A record is the player's own memory, so no fog
##   hides it: it may be stale (the building died out of sight) and it may be of a building the
##   player sees now, which `seen_rows` lists as well. `ghost_of(id)` finds a record by building id
##   and `ghost_pos(i)` gives its position, the footprint centre in milli-tiles as `row_pos` gives
##   it for a live building.
## - Plan row P172 (ADR 0030 section 7), all from data a player may know or its own state: the
##   combat and strike type tables (`type_max_hp`, `type_armour`, `type_sight`, `type_faction`,
##   `type_strike_kind`, `type_strike_radius`, `type_charge_ticks`, and `type_range`,
##   `type_min_range` and `type_vs_armour`, read through the type's weapon), the own-row getters
##   `row_ready_tick` and `row_offline_until` (MISSING for any row that is not the player's own:
##   an enemy's charge and blackout stay hidden), the pending ruptures that every player sees
##   (`warned_x`, `warned_y`, `warned_tick`, one entry per player with a rupture pending, ascending
##   player; the owner is not listed), the player's own pending landing tick `own_strike_tick`
##   (0 = none; own state only, so the AI can obey ADR 0030 section 1's "not while the player's
##   rupture is pending") and the rule caps `unit_cap` and `building_cap`; and, from P233, every
##   player's map sweep as the field `reveal_state` (0 off, 1 on, 2 paused: public, ADR 0036
##   section 11). No enemy order, cargo, charge, credits or queue is exposed.
## - The mission's public state (ADR 0056 section 11, P706), empty without a mission: the flags
##   (`mission_flags`), the objectives' states (`mission_obj_state`) and the area records
##   (`mission_areas`, `MissionLoad.Area`), which the player's HUD shows; and `own_mission(id)`, for
##   a row of the player's own mission groups only, MISSION_MEMBER, MISSION_KEEP (an AI_KEEP group)
##   and MISSION_HOLDING (the building of a captive site, P706b). Another player's groups, members,
##   captive records and items are not copied.
## - The rules, which no fog hides: the type tables the AI reads (`type_cost`, `type_tab`, ...),
##   `type_index_of(id)`, `is_refinery(type)`, and the World's constants it needs, re-exported
##   (`Tab`, `HarvestMode`, `Order`, `Layer`, `TABS`, `MILLI_PER_TILE`, `TILE_CENTRE`,
##   `ARMOUR_CLASSES`).
##
## Aliasing (ADR 0012 section 2, ADR 0038 section 4): GDScript passes a packed array by reference,
## so an array taken from the World without copying is the World's own and live. The view holds
## none: every array is a `duplicate()` made in `of` (the lists, the slices of the player's state
## and last-seen records, the type tables, the type ids, the row columns behind the getters, the
## placement input of `PlacementInput.copy_of_world`, and the seven arrays of `columns()`, which
## are copies of their own). A copy of a packed array shares its storage until
## one side writes, so a view costs reference counts, and the World forks an array on its next
## write to it. So a view, or a column taken from one, is made, read and dropped within one think,
## never kept across a tick (Note 2026-12-01, ADR 0065, accepted: a later seat's view of a think
## slot is kept from the slot's first tick to its own think, at most the slot's length; the copies
## make that safe), and a write to the World after `of` changes no answer of the view; a
## row index is good only for the tick it was made on (the table compacts when a row dies). The
## per-row getters are for event cadence, not a per-tick loop. A new field is a copy or an int.
##
## Hidden rows (plan row P198): `columns()` holds every row of the World. A caller indexes it only
## with a row of `own_rows` or `seen_rows` or a `row_of()` answer of 0 or more, as the getters do;
## tests enforce it (tests/ai/test_ai_poisoned_view.gd, the scan in tests/project).

## The World's enums the AI names, re-exported with the World's values (a test pins each pair), so
## that `game/ai` never names `World`: the production tabs, the harvest modes of a harvester row,
## the orders of a row and the layer bits of a type and a weapon.
enum Tab {
	STRUCTURES = World.Tab.STRUCTURES,
	INFANTRY = World.Tab.INFANTRY,
	VEHICLES = World.Tab.VEHICLES,
	FLIGHT = World.Tab.FLIGHT,
	RESEARCH = World.Tab.RESEARCH,
}
enum HarvestMode {
	IDLE = World.HarvestMode.IDLE,
	SEEK = World.HarvestMode.SEEK,
	MINE = World.HarvestMode.MINE,
	RETURN = World.HarvestMode.RETURN,
	UNLOAD = World.HarvestMode.UNLOAD,
}
## The arrays of `columns()`.
enum Column { ID, OWNER, TYPE, X, Y, HP, BUILD_LEFT }
## The layer bits of `type_layer_bit` and `weapon_targets` (P238): a weapon may hit a row when
## `weapon_targets & type_layer_bit` is not 0.
enum Layer {
	GROUND = World.Layer.GROUND,
	AIR = World.Layer.AIR,
	LOW_AIR = World.Layer.LOW_AIR,
}
enum Order {
	IDLE = World.Order.IDLE,
	ATTACK_MOVE = World.Order.ATTACK_MOVE,
	MOVE = World.Order.MOVE,
	ATTACK = World.Order.ATTACK,
}

## The answer for what the player cannot see or ask: a hidden row, a row index outside the table, an
## own column of someone else's row, an id or a type name that no row or type has.
const MISSING: int = -1
## Ticks between the view a Command is made from and the step that applies it (ADR 0038 section 1).
const COMMAND_LAG_TICKS: int = 1
## How many production tabs there are, and the units of a position: 1 tile is 1,000 milli-tiles
## and a building's position is its footprint centre (origin * 1000 + foot * 500).
const TABS: int = World.TABS
const MILLI_PER_TILE: int = World.MILLI_PER_TILE
const TILE_CENTRE: int = World.TILE_CENTRE
## The values of `_shown`, one byte per row of the table.
const _HIDDEN: int = 0
const _OWN: int = 1
const _SEEN: int = 2
## The largest id a column of the World can hold (its ids are 32-bit ints, counted up from 1).
const _MAX_ID: int = 0x7FFFFFFF
## The armour classes of `World.Armour` (a test pins them equal), the width of `type_vs_armour`.
const ARMOUR_CLASSES: int = 4
## `own_mission`'s bits: the row is a member of one of the player's mission groups, and that group
## is AI_KEEP (its controller leaves it where the mission put it).
const MISSION_MEMBER: int = 1
const MISSION_KEEP: int = 2
## The player's building that holds a captive site's records (P706b): never sold or mended.
const MISSION_HOLDING: int = 4

## The player the view is for, the World's tick it was made on, and the map's size in tiles. A cell
## is `tile_row * map_cols + tile_col`, as `World.cell_of`.
var player: int = 0
var tick: int = 0
## Ticks from this view to the step that applies a Command made from it: `COMMAND_LAG_TICKS` (1)
## unless the AI driver sets more (ADR 0065, accepted: the seats of a think slot land together).
var lag_ticks: int = COMMAND_LAG_TICKS
var map_cols: int = 0
var map_rows: int = 0
## The exit tile of a producing building type, SOUTH side (`World.type_exit_x/y`), copies (P1215-2).
var type_exit_x: PackedInt32Array = PackedInt32Array()
var type_exit_y: PackedInt32Array = PackedInt32Array()
## The map's own symmetry (`MapRelief.SYM_HALF_TURN` or `SYM_TRANSPOSE`, ADR 0055 section 8): static
## map data, so the AI knows where the mirror of a tile lies without naming a map.
var map_symmetry: int = 0
## The map's ore cells as `tile_row * map_cols + tile_col`: their places are static terrain, whether
## the player has seen them is not (the AI keeps to `is_explored` cells); the ore left is read only
## as the stage a player sees on an explored cell (`ore_stage`).
var ore_cells: PackedInt32Array = PackedInt32Array()
## The `World.HarvestKind` of each `ore_cells` entry and whether the match mixes two kinds (ADR 0061
## section 5): static public map data, like the cells. With `ore_mixed` 0 a harvester takes any
## cell. `type_harvest_kind` is the kind a type takes.
var ore_kind: PackedByteArray = PackedByteArray()
var ore_mixed: int = 0
var type_harvest_kind: PackedInt32Array = PackedInt32Array()
## The player's credits, and its power: the totals of the buildings' `type_power` (made is the
## positive entries, used the negative ones as positive numbers) and whether it is on low power.
var credits: int = 0
var power_made: int = 0
var power_used: int = 0
var low_power: bool = false
## The rows the player owns, and the rows of other owners that it sees: ascending World rows.
var own_rows: PackedInt32Array = PackedInt32Array()
var seen_rows: PackedInt32Array = PackedInt32Array()
## The stance of each own row (ADR 0037 section 15): one entry per `own_rows` entry, in the same
## order (find a row's at `own_rows.bsearch(row)`); 0 normal, 1 hold position. Own state only (no
## other player's row is in it), a copy (ADR 0038 section 4).
var own_stance: PackedInt32Array = PackedInt32Array()
## The mines (ADR 0037 section 8), copies: the player's own (`own_mines` the cells, `own_mine_id`
## and `own_mine_armed`, the tick each arms, in step, ascending mine id; no fog hides them) and the
## ones it found (`known_mines` the cells, `known_mine_id` and `known_mine_owner` in step, the order
## of its records in `MineMemory`). A mine it has not found is in neither list.
var own_mines: PackedInt32Array = PackedInt32Array()
var own_mine_id: PackedInt32Array = PackedInt32Array()
var own_mine_armed: PackedInt32Array = PackedInt32Array()
var known_mines: PackedInt32Array = PackedInt32Array()
var known_mine_id: PackedInt32Array = PackedInt32Array()
var known_mine_owner: PackedInt32Array = PackedInt32Array()
## The player's queues: `queue_slots` places per tab, `queue_count[tab]` of them in use with the
## head first in `queue_type[tab * queue_slots]` (-1 in a free place), and `queue_progress[tab]` the
## head's progress in hundredths of a tick (`Production.PROGRESS_PER_TICK` a tick). `rally_x` and
## `rally_y` are the tab's rally point in milli-tiles, -1 for none. Copies, one entry per tab.
var queue_slots: int = 0
var queue_count: PackedInt32Array = PackedInt32Array()
var queue_progress: PackedInt32Array = PackedInt32Array()
var queue_type: PackedInt32Array = PackedInt32Array()
var rally_x: PackedInt32Array = PackedInt32Array()
var rally_y: PackedInt32Array = PackedInt32Array()
## The mission's public state (see the header), copies.
var mission_flags: PackedInt32Array = PackedInt32Array()
var mission_obj_state: PackedInt32Array = PackedInt32Array()
var mission_areas: PackedInt32Array = PackedInt32Array()
## The player's last-seen records: how many, and the four columns, one entry per record, in the
## order of the World's block (`LastSeen`). Copies; a column is as long as `ghost_count`.
var ghost_count: int = 0
var ghost_id: PackedInt32Array = PackedInt32Array()
var ghost_type: PackedInt32Array = PackedInt32Array()
var ghost_owner: PackedInt32Array = PackedInt32Array()
var ghost_cell: PackedInt32Array = PackedInt32Array()
## Copies of the World's type tables, one entry per type index (its names and meanings): a cost in
## credits, the tab a type is built on and the type it requires (-1 for none), the tab a building
## produces (-1), the footprint in tiles (0 for a unit), the speed in milli-tiles a tick (0 for a
## building), the weapon index (-1 for none), a harvester's cargo capacity (0), the power a
## building makes (positive) or uses (negative), and the ticks a type takes to build.
var type_cost: PackedInt32Array = PackedInt32Array()
var type_tab: PackedInt32Array = PackedInt32Array()
var type_requires: PackedInt32Array = PackedInt32Array()
var type_produces: PackedInt32Array = PackedInt32Array()
var type_foot_w: PackedInt32Array = PackedInt32Array()
var type_foot_h: PackedInt32Array = PackedInt32Array()
var type_speed: PackedInt32Array = PackedInt32Array()
var type_weapon: PackedInt32Array = PackedInt32Array()
var type_harvest: PackedInt32Array = PackedInt32Array()
var type_power: PackedInt32Array = PackedInt32Array()
var type_build_ticks: PackedInt32Array = PackedInt32Array()
## More type tables (P172), copies, one entry per type index: hit points, the armour class
## (`World.Armour`), the type's weapon range and minimum range in milli-tiles (0 for a type
## without a weapon), sight in milli-tiles as the World keeps it (the radius of the fog's disc), the
## faction (an index into the World's faction ids, -1 for none), the strike kind (0 none, 1
## rupture, 2 blackout, 3 sweep), its radius in milli-tiles and its charge in ticks.
var type_max_hp: PackedInt32Array = PackedInt32Array()
var type_armour: PackedInt32Array = PackedInt32Array()
var type_range: PackedInt32Array = PackedInt32Array()
var type_min_range: PackedInt32Array = PackedInt32Array()
var type_sight: PackedInt32Array = PackedInt32Array()
var type_faction: PackedInt32Array = PackedInt32Array()
var type_strike_kind: PackedInt32Array = PackedInt32Array()
## 1 for a radar building (`type_radar`; static type data, P576), else 0.
var type_radar: PackedInt32Array = PackedInt32Array()
var type_strike_radius: PackedInt32Array = PackedInt32Array()
var type_charge_ticks: PackedInt32Array = PackedInt32Array()
## The percent the type's weapon does against each armour class, flat `type * 4 + class`; all 0 for
## a type without a weapon.
var type_vs_armour: PackedInt32Array = PackedInt32Array()
## The air layer (ADR 0036 sections 3 and 5), copies of the World's rule tables, which no fog hides:
## each type's layer bit (`World.Layer`: 1 ground, 2 air, 4 low air) and, by weapon index (through
## `type_weapon`), the layers a weapon may hit. A weapon may hit a row when `weapon_targets &
## type_layer_bit` is not 0.
var type_layer_bit: PackedInt32Array = PackedInt32Array()
var weapon_targets: PackedInt32Array = PackedInt32Array()
## The repair role of each type (ADR 0036 section 2, ADR 0037 sections 5 and 6), copies of the rule
## tables: the move classes it serves (a mask: foot 1, wheeled 2, tracked 4, air 8; 0 = no role) and
## the rows it serves per turn. The AI finds the repair building and the medic of its faction by
## them, so a roster without such a type changes nothing.
var type_repair_classes: PackedInt32Array = PackedInt32Array()
var type_repair_slots: PackedInt32Array = PackedInt32Array()
## The air and tech tables (P250), copies of the rule tables: each type's pads (an airfield's: the
## aircraft it holds), the upgrade a research item gives (-1 for every other type) and, per upgrade,
## the types it changes (`upgrade_types` from `upgrade_type_first`, `upgrade_type_count` entries).
var type_pads: PackedInt32Array = PackedInt32Array()
var type_upgrade: PackedInt32Array = PackedInt32Array()
var upgrade_stat: PackedInt32Array = PackedInt32Array()  ## Per upgrade, `UpgradeDef.Stat`.
## The deploy rules (ADR 0063 section 1): the type a vehicle becomes (-1 = none) and its set-up
## ticks. Rules, so no fog hides them.
var type_deploys_to: PackedInt32Array = PackedInt32Array()
var type_deploy_ticks: PackedInt32Array = PackedInt32Array()
var upgrade_type_first: PackedInt32Array = PackedInt32Array()
var upgrade_type_count: PackedInt32Array = PackedInt32Array()
var upgrade_types: PackedInt32Array = PackedInt32Array()
## The mine rules the AI's layer manager reads (ADR 0037 section 8, P295): per type the mine weapon
## index (-1: not a layer), the mine's price and the move class (`World.MoveClass`); the rules'
## cap per player, ticks a lay takes and ticks a sweep takes.
var type_mine_weapon: PackedInt32Array = PackedInt32Array()
var type_mine_cost: PackedInt32Array = PackedInt32Array()
var type_move_class: PackedInt32Array = PackedInt32Array()
var mine_cap: int = 0
var mine_lay_ticks: int = 0
var sweep_ticks: int = 0
## The pending ruptures, which every player sees (ADR 0023 section 10's warning): point in
## milli-tiles and the landing tick, one entry per player that has one, ascending player.
var warned_x: PackedInt32Array = PackedInt32Array()
var warned_y: PackedInt32Array = PackedInt32Array()
var warned_tick: PackedInt32Array = PackedInt32Array()
## The viewing player's own pending rupture: its landing tick, 0 when none is pending. Own state
## only; no other player's tick is ever copied here (theirs are in the `warned_*` lists). Test it
## for 0 and never compare it with a stamp: the sim drops a RUPTURE or BLACKOUT SUPERWEAPON while it
## is set, one stamped at the landing tick itself included (COMMANDS runs before FIRE clears it). A
## blackout never sets it, so a rupture may follow a blackout in the same think; only a sweep (ADR
## 0036 section 11) may follow a rupture.
var own_strike_tick: int = 0
## Whether the viewing player still plays (`Sim.playing`: not defeated). The sim drops a defeated
## player's SUPERWEAPON, PLACE, QUEUE and the like, so the AI sends none (P848b). Public: the match
## shows who is out.
var playing: bool = false
## Every player's map sweep, one entry per player (index 0 is neutral), a `Reveal.State`: 0 no
## sweep, 1 on, 2 paused (a blackout on the space centre, or its owner on low power; ADR 0036
## section 11). Public knowledge for every player, because the enemy sees the warning and the
## indicator. A copy. A caller indexes it by player and checks the size itself (a hand-built World
## may leave it empty).
var reveal_state: PackedInt32Array = PackedInt32Array()
## The viewing player's own researched upgrades, one bit per upgrade (the order of the World's
## `upgrade_ids`; ADR 0036 section 10). Own state only: no other player's bits are copied.
var upgrades: int = 0
## The rule caps per player. 0 allows nothing (`Placement` and `ProductionSpawn` refuse at the cap);
## `unit_cap` counts mobile rows (`type_speed` above 0, tankers included) and the
## player's squads aboard carriers.
var unit_cap: int = 0
var building_cap: int = 0

## The row columns, copies of the World's (see the header): behind the getters, which hide the rows
## the player does not see. `_shown` holds `_OWN`, `_SEEN` or `_HIDDEN` for each row.
var _ids: PackedInt32Array = PackedInt32Array()
var _owner: PackedInt32Array = PackedInt32Array()
var _type: PackedInt32Array = PackedInt32Array()
var _pos_x: PackedInt32Array = PackedInt32Array()
var _pos_y: PackedInt32Array = PackedInt32Array()
var _hp: PackedInt32Array = PackedInt32Array()
var _build_left: PackedInt32Array = PackedInt32Array()
var _order: PackedInt32Array = PackedInt32Array()
var _target: PackedInt32Array = PackedInt32Array()
var _harvest_mode: PackedInt32Array = PackedInt32Array()
var _home: PackedInt32Array = PackedInt32Array()
var _ammo: PackedInt32Array = PackedInt32Array()
## The shot caps (`type_ammo`) and the player's slice of `mod_ammo`, for `row_ammo_short`.
var _type_ammo: PackedInt32Array = PackedInt32Array()
var _mod_ammo: PackedInt32Array = PackedInt32Array()
var _ready_tick: PackedInt32Array = PackedInt32Array()
var _offline_until: PackedInt32Array = PackedInt32Array()
var _cargo: PackedInt32Array = PackedInt32Array()
var _carry_mode: PackedInt32Array = PackedInt32Array()
var _deploy_cell: PackedInt32Array = PackedInt32Array()
var _shown: PackedByteArray = PackedByteArray()
var _public: Array[PackedInt32Array] = []
## The type ids (a copy: the World's own typed array is shared by reference), and the dock offsets
## that make a type a refinery.
var _type_ids: Array[StringName] = []
var _dock_x: PackedInt32Array = PackedInt32Array()
var _dock_y: PackedInt32Array = PackedInt32Array()
## What `Placement.reason` and `is_explored` read: its arrays are copies too; it keeps no World.
var _input: PlacementInput = null
## What `deploy_placement` reads: the input of what the player knows (`PlacementKnown`), built on
## the first call.
var _known: PlacementInput = null
## The World's terrain cost table, a copy: the static passability `relief_facts` walks.
var _terrain_cost: PackedByteArray = PackedByteArray()
## The ore left in each `ore_cells` entry and the most a cell holds, copies: read only through
## `ore_stage`, never handed out raw (plan row 104).
var _ore_amount: PackedInt32Array = PackedInt32Array()
var _ore_most: int = 0
## The player's own slice of `mission_allowed`, one byte per type (`own_allowed`).
var _allowed: PackedByteArray = PackedByteArray()
## The LIVE members of the player's own mission groups, ids ascending, and their MISSION_* bits.
var _member_id: PackedInt32Array = PackedInt32Array()
var _member_bits: PackedInt32Array = PackedInt32Array()


## The view of `player` on `world` as it stands. One pass over the rows (`_take_rows`) and a few
## slices of the player's own state; nothing is written to the World.
static func of(world: World, player: int) -> PlayerView:
	var view: PlayerView = PlayerView.new()
	view.player = player
	view.tick = world.tick
	view.map_cols = world.map_cols
	view.ore_cells = world.ore_cell.duplicate()
	view.ore_kind = world.ore_kind.duplicate()
	view.ore_mixed = world.ore_mixed
	view._ore_amount = world.ore_amount.duplicate()
	view._ore_most = maxi(world.ore_cell_max, 1)  # As the field art reads it.
	view.map_rows = world.map_rows
	view.map_symmetry = world.map_symmetry
	view._input = PlacementInput.copy_of_world(world)
	view._terrain_cost = world.terrain_cost.duplicate()
	view._take_tables(world)
	view._take_player(world)
	view._take_ghosts(world)
	view._take_mines(world)
	view._take_warned(world)
	view.reveal_state = world.reveal.duplicate()
	view.playing = Sim.playing(world, player)
	view.upgrades = world.upgrades[player] if player < world.upgrades.size() else 0
	view._take_mission(world)
	view._take_rows(world)
	return view


## The MISSION_* bits of the row with id `id`: 0 for a row in none of the player's own mission
## groups, and for any id that is not the player's (another player's groups are not copied).
func own_mission(id: int) -> int:
	var at: int = _member_id.bsearch(id)
	return _member_bits[at] if at < _member_id.size() and _member_id[at] == id else 0


## The row of unit `id`, or MISSING when no row of the player's view has that id.
func row_of(id: int) -> int:
	var at: int = _ids.bsearch(id)
	if at < _ids.size() and _ids[at] == id and _level(at) != _HIDDEN:
		return at
	return MISSING


## The row columns as whole arrays, indexed by `Column` (plan row P198), for a manager's loop that
## would otherwise call `row_id`, `row_type`... five times a row. One copy per view, shared by every
## manager of a think; a write never reaches the World. Index only with a row of `own_rows` or
## `seen_rows` or a `row_of()` answer >= 0, where they hold what the `row_*` reads give; the oracle
## test enforces that no caller reads any other row (one the player cannot see).
func columns() -> Array[PackedInt32Array]:
	return _public


## The public columns of an own or a seen row: its id, owner (0 is neutral), type index, position
## in milli-tiles and hit points.
func row_id(row: int) -> int:
	return _ids[row] if _level(row) != _HIDDEN else MISSING


func row_owner(row: int) -> int:
	return _owner[row] if _level(row) != _HIDDEN else MISSING


func row_type(row: int) -> int:
	return _type[row] if _level(row) != _HIDDEN else MISSING


func row_pos(row: int) -> Vector2i:
	if _level(row) == _HIDDEN:
		return Vector2i(MISSING, MISSING)
	return Vector2i(_pos_x[row], _pos_y[row])


func row_hp(row: int) -> int:
	return _hp[row] if _level(row) != _HIDDEN else MISSING


## The construction work left of an own or a seen row in hundredths of a tick
## (`Production.PROGRESS_PER_TICK` a tick): 0 for a complete building and for a unit, above 0 for a
## site (ADR 0026). MISSING for a hidden row.
func row_build_left(row: int) -> int:
	return _build_left[row] if _level(row) != _HIDDEN else MISSING


## The own columns of an own row, MISSING for any other: its order (`Order`), its harvest mode
## (`HarvestMode`) and its home, the id of the refinery a harvester unloads at (0 for none).
func row_order(row: int) -> int:
	return _order[row] if _level(row) == _OWN else MISSING


## The id an own row's weapon aims at (`World.target`, 0 for none), MISSING for any other row.
func row_target(row: int) -> int:
	return _target[row] if _level(row) == _OWN else MISSING


func _row_harvest_mode(row: int) -> int:
	return _harvest_mode[row] if _level(row) == _OWN else MISSING


func row_home(row: int) -> int:
	return _home[row] if _level(row) == _OWN else MISSING


## The shots an own row lacks of its cap (`type_ammo` plus the player's `mod_ammo`, as `Air` counts
## it), 0 when full or for a type with no cap; MISSING for a row that is not the player's own.
func row_ammo_short(row: int) -> int:
	if _level(row) != _OWN:
		return MISSING
	var type: int = _type[row]
	var cap: int = _entry(_type_ammo, type)
	if cap <= 0:
		return 0
	return maxi(cap + _entry(_mod_ammo, type) - _ammo[row], 0)


## The stamp from which an own strike building may fire, and the stamp until which an own building
## is offline after a blackout. MISSING for a row that is not the player's own. The sim compares
## against the stamp of a Command: the shipped path applies a think of `view.tick` in the step
## whose stamp is `view.tick + 2` (ADR 0038, lag 1), the tests/ai rigs in `view.tick + 1` (lag 0).
## The checks below use the earlier stamp, which is safe because both are monotone: charged when
## `view.tick + 1 >= row_ready_tick(row)`, online when `row_offline_until(row) <= view.tick + 1`.
## `offline_until` is never reset to 0, so do not test for `== 0`. A strike building still under
## construction reads `ready_tick` 0: check `row_build_left(row) == 0` as well.
func row_ready_tick(row: int) -> int:
	return _ready_tick[row] if _level(row) == _OWN else MISSING


func row_offline_until(row: int) -> int:
	return _offline_until[row] if _level(row) == _OWN else MISSING


## Whether an own building's repair switch is on (`Mend`, ADR 0037 section 4: the row's `cargo`),
## 1 or 0; MISSING for a row that is not the player's own, so an enemy's switch is never read, and
## for an own row with no footprint (a unit's `cargo` is its load, not a switch).
func row_mend(row: int) -> int:
	if _level(row) != _OWN or _entry(type_foot_w, _type[row]) < 1:
		return MISSING
	return _cargo[row]


## The deploy target of an own or a seen row (ADR 0063 section 6): the footprint origin cell + 1 a
## vehicle heads for or sets up on, 0 for none. An own row always shows it; a seen enemy row only
## once its set-up has started (the vehicle then stands on the spot), never while it drives, so
## that row answers 0 as a row that does not deploy. MISSING for a hidden row.
func row_deploy_cell(row: int) -> int:
	var level: int = _level(row)
	if level == _HIDDEN:
		return MISSING
	return _deploy_cell[row] if level == _OWN or _setting_up(row) else 0


## How far an own or a seen row's set-up has come, in percent (0-100): 0 for a row that is not
## setting up, as `row_deploy_cell` hides the enemy's driving, and 100 from its `ready_tick` on.
## MISSING for a hidden row.
@warning_ignore("integer_division")
func row_deploy_progress(row: int) -> int:
	if _level(row) == _HIDDEN:
		return MISSING
	if not _setting_up(row):
		return 0
	var total: int = _entry(type_deploy_ticks, _type[row])
	if total < 1:
		return 0
	return clampi((total - (_ready_tick[row] - tick)) * 100 / total, 0, 100)


## Whether row `row` stands on its deploy spot and counts down (`Deploy.DEPLOYING` with a
## `ready_tick` above 0).
func _setting_up(row: int) -> bool:
	return _carry_mode[row] == Deploy.DEPLOYING and _ready_tick[row] > 0


## Whether type `type` is one the mission lets this player build (ADR 0056 section 10): the
## player's own slice of `mission_allowed`, the rule `Production.apply_queue` and `apply_place` use,
## so a controller never sends a refused QUEUE or PLACE. True for every type without a mission (and
## for a type past the slice, as `Production.allowed`). Another player's limits are not copied.
func own_allowed(type: int) -> bool:
	return type < 0 or type >= _allowed.size() or _allowed[type] == 1


## Whether the head of the STRUCTURES queue is built and waits for a PLACE: the condition
## `Production.apply_place` tests first (the placement's own answer is `placement`), a head the
## mission forbids now included.
func structure_ready() -> bool:
	var tab: int = Tab.STRUCTURES
	if tab >= queue_count.size() or queue_count[tab] == 0:
		return false
	var head: int = queue_type[tab * queue_slots]
	if head < 0 or head >= type_build_ticks.size() or not own_allowed(head):
		return false
	return queue_progress[tab] >= type_build_ticks[head] * Production.PROGRESS_PER_TICK


## Whether the cell (`tile_row * map_cols + tile_col`) has been explored by the player: false
## outside the map. A player the fog has no block for (the neutral 0, or past the fog's players),
## and a fog whose block is not the map's, have hidden nothing (`Placement` reads it alike).
func is_explored(cell: int) -> bool:
	var cells: int = map_cols * map_rows
	if cell < 0 or cell >= cells:
		return false
	if player < 1 or player > _input.fog_player_count or _input.fog_cells != cells:
		return true
	var at: int = (player - 1) * cells + cell
	return at < _input.explored.size() and _input.explored[at] != 0


## The `OreStage` of `ore_cells` entry `index` as the player sees it now: the field art shows the
## stage of every explored cell (dimmed under the fog), and nothing of a cell it never explored.
## -1 for a cell not explored, an index outside the list, or a view built without the amounts.
func ore_stage(index: int) -> int:
	if index < 0 or index >= ore_cells.size() or index >= _ore_amount.size():
		return -1
	if not is_explored(ore_cells[index]):
		return -1
	return OreStage.of(_ore_amount[index], _ore_most)


## `Placement.reason` for this player: the `Placement.Reason` that a building of `type_index` with
## its top-left tile at (`col`, `row`) gets now, 0 (OK) when a PLACE there would be applied. With
## `lag` above 0 a mobile row counts as far as it can move in that many ticks (`lag_ticks` for a
## Command sent from this view), so OK holds when the PLACE lands later.
func placement(type_index: int, col: int, row: int, lag: int = 0) -> int:
	return Placement.reason(_input, player, type_index, col, row, lag)


## The Reason for the building the own vehicle `vehicle_row` becomes (`type_deploys_to`) with its
## top-left tile at (`col`, `row`), judged by what the player knows (ADR 0063 section 6,
## `Placement.known_reason`): no reach, the vehicle's own disc ignored, the ground from the terrain
## and the known footprints, OCCUPIED from own and seen rows only. MISSING for a row that is not an
## own deployer. The answer a DEPLOY applied after `lag` ticks gets from the sim, unless something
## unseen is in the way (the arrival check then refuses it).
func deploy_placement(vehicle_row: int, col: int, row: int, lag: int = 0) -> int:
	if _level(vehicle_row) != _OWN or _type[vehicle_row] >= type_deploys_to.size():
		return MISSING
	var target: int = type_deploys_to[_type[vehicle_row]]
	if target < 0:
		return MISSING
	if _known == null:
		_known = _known_input()
	return Placement.known_reason(_known, player, target, col, row, lag, vehicle_row)


## The input `deploy_placement` reads: the known rows, the last-seen buildings and the footprints
## reserved by own and seen vehicles that are setting up (P861b: the sim blocks a seen enemy's
## footprint too; an unseen one stays unknown).
@warning_ignore("integer_division")
func _known_input() -> PlacementInput:
	var ghost_x: PackedInt32Array = PackedInt32Array()
	var ghost_y: PackedInt32Array = PackedInt32Array()
	for record: int in ghost_count:
		var at: Vector2i = ghost_pos(record)
		ghost_x.append(at.x)
		ghost_y.append(at.y)
	var reserved: Array[Rect2i] = []
	var known_rows: PackedInt32Array = own_rows + seen_rows
	for known: int in known_rows:
		var spot: int = _deploy_cell[known] - 1
		var type: int = _type[known]
		var target: int = (
			type_deploys_to[type] if type >= 0 and type < type_deploys_to.size() else -1
		)
		if spot < 0 or target < 0 or not _setting_up(known) or map_cols < 1:
			continue
		reserved.append(
			Rect2i(
				spot % map_cols,
				spot / map_cols,
				_entry(type_foot_w, target),
				_entry(type_foot_h, target)
			)
		)
	return PlacementKnown.build(
		_input, _terrain_cost, player, _shown, ghost_type, ghost_owner, ghost_x, ghost_y, reserved
	)


## The static relief facts of the map (ADR 0055 section 11, `ReliefFacts`) with the ground distance
## from `home_cell` (a cell, MISSING for none): the height copy, the plateaus, the ramps as mouths.
## Inactive and empty on a map with no high cell. A view lives one think, so the AI keeps the answer
## in its memory and asks once per match.
func relief_facts(home_cell: int) -> ReliefFacts:
	return ReliefFacts.build(
		_input.height, _input.terrain, _terrain_cost, map_cols, map_rows, home_cell
	)


## The type index of the type id `id` (`&"refinery"`), MISSING when the roster has none.
func type_index_of(id: StringName) -> int:
	return _type_ids.find(id)


## Whether `type` is a refinery: a building type whose dock is not (0, 0), the tile that harvesters
## unload at (`Harvest` asks the same). False for a type outside the table.
func is_refinery(type: int) -> bool:
	return _entry(_dock_x, type) != 0 or _entry(_dock_y, type) != 0


## The dock offset of `type` as authored, for the SOUTH side ((0, 0): none). P697g's site ranking
## turns it to a slot's facing (`Buildings.turned`), as the sim does for a placed refinery.
func dock_of(type: int) -> Vector2i:
	return Vector2i(_entry(_dock_x, type), _entry(_dock_y, type))


## The record of the building `id` in the player's memory, MISSING when it has none (an id is a
## positive 32-bit int; a wider one would be compared by its low 32 bits, so it has no record).
func ghost_of(id: int) -> int:
	if id < 1 or id > _MAX_ID:
		return MISSING
	return ghost_id.find(id)


## The position, in milli-tiles, of the building that record `record` remembers: the centre of its
## footprint, which is where `Buildings.add` puts a building whose tile `ghost_cell` is (a footprint
## of odd width has its centre in the middle of the tile, one of even width on the tile's west
## edge, and the same for the height). (MISSING, MISSING) for a record outside the list and for a
## type without a footprint.
@warning_ignore("integer_division")
func ghost_pos(record: int) -> Vector2i:
	if record < 0 or record >= ghost_cell.size() or map_cols < 1:
		return Vector2i(MISSING, MISSING)
	var type: int = ghost_type[record]
	var width: int = _entry(type_foot_w, type)
	var height: int = _entry(type_foot_h, type)
	if width < 1 or height < 1:
		return Vector2i(MISSING, MISSING)
	var cell: int = ghost_cell[record]
	return Vector2i(
		cell % map_cols * MILLI_PER_TILE + width % 2 * TILE_CENTRE,
		cell / map_cols * MILLI_PER_TILE + height % 2 * TILE_CENTRE
	)


## Copies of the World's type tables and type ids (a dozen entries each, so a caller that writes
## one writes its own), the two rule caps and the weapon tables.
func _take_tables(world: World) -> void:
	type_cost = world.type_cost.duplicate()
	type_tab = world.type_tab.duplicate()
	type_requires = world.type_requires.duplicate()
	type_produces = world.type_produces.duplicate()
	type_foot_w = world.type_foot_w.duplicate()
	type_foot_h = world.type_foot_h.duplicate()
	type_speed = world.type_speed.duplicate()
	type_weapon = world.type_weapon.duplicate()
	type_harvest = world.type_harvest.duplicate()
	type_harvest_kind = world.type_harvest_kind.duplicate()
	type_power = world.type_power.duplicate()
	type_build_ticks = world.type_build_ticks.duplicate()
	_dock_x = world.type_dock_x.duplicate()
	type_exit_x = world.type_exit_x.duplicate()
	type_exit_y = world.type_exit_y.duplicate()
	_dock_y = world.type_dock_y.duplicate()
	_type_ids = world.type_ids.duplicate()
	type_max_hp = world.type_max_hp.duplicate()
	type_armour = world.type_armour.duplicate()
	type_sight = world.type_sight.duplicate()
	type_faction = world.type_faction.duplicate()
	type_strike_kind = world.type_strike_kind.duplicate()
	type_radar = world.type_radar.duplicate()
	type_strike_radius = world.type_strike_radius.duplicate()
	type_charge_ticks = world.type_charge_ticks.duplicate()
	type_layer_bit = world.type_layer_bit.duplicate()
	weapon_targets = world.weapon_targets.duplicate()
	type_repair_classes = world.type_repair_classes.duplicate()
	type_repair_slots = world.type_repair_slots.duplicate()
	type_pads = world.type_pads.duplicate()
	type_upgrade = world.type_upgrade.duplicate()
	upgrade_stat = world.upgrade_stat.duplicate()
	type_deploys_to = world.type_deploys_to.duplicate()
	type_deploy_ticks = world.type_deploy_ticks.duplicate()
	upgrade_type_first = world.upgrade_type_first.duplicate()
	upgrade_type_count = world.upgrade_type_count.duplicate()
	upgrade_types = world.upgrade_types.duplicate()
	type_mine_weapon = world.type_mine_weapon.duplicate()
	type_mine_cost = world.type_mine_cost.duplicate()
	type_move_class = world.type_move_class.duplicate()
	mine_cap = world.mine_cap
	mine_lay_ticks = world.mine_lay_ticks
	sweep_ticks = world.sweep_ticks
	unit_cap = world.unit_cap
	building_cap = world.building_cap
	_take_weapon_tables(world)


## `type_range`, `type_min_range` and `type_vs_armour`, read through each type's weapon.
func _take_weapon_tables(world: World) -> void:
	var weapons: PackedInt32Array = world.type_weapon
	var ranges: PackedInt32Array = world.weapon_range
	var min_ranges: PackedInt32Array = world.weapon_min_range
	var percents: PackedInt32Array = world.weapon_vs_armour
	var types: int = weapons.size()
	var made_range: PackedInt32Array = PackedInt32Array()
	var made_min: PackedInt32Array = PackedInt32Array()
	var made_percent: PackedInt32Array = PackedInt32Array()
	made_range.resize(types)
	made_min.resize(types)
	made_percent.resize(types * ARMOUR_CLASSES)
	for type: int in types:
		var weapon: int = weapons[type]
		if weapon < 0 or weapon >= ranges.size():
			continue
		made_range[type] = ranges[weapon]
		if weapon < min_ranges.size():
			made_min[type] = min_ranges[weapon]
		# `_entry` written out: the tables are rebuilt on every view.
		var from: int = weapon * ARMOUR_CLASSES
		var to: int = type * ARMOUR_CLASSES
		for armour: int in mini(ARMOUR_CLASSES, percents.size() - from):
			made_percent[to + armour] = percents[from + armour]
	type_range = made_range
	type_min_range = made_min
	type_vs_armour = made_percent


## The pending ruptures: one entry for each player past 0 whose `strike_tick` is set.
func _take_warned(world: World) -> void:
	var ticks: PackedInt32Array = world.strike_tick
	var xs: PackedInt32Array = world.strike_x
	var ys: PackedInt32Array = world.strike_y
	var players: int = mini(ticks.size(), mini(xs.size(), ys.size()))
	var made_x: PackedInt32Array = PackedInt32Array()
	var made_y: PackedInt32Array = PackedInt32Array()
	var made_tick: PackedInt32Array = PackedInt32Array()
	for who: int in range(1, players):
		if ticks[who] > 0:
			made_x.append(xs[who])
			made_y.append(ys[who])
			made_tick.append(ticks[who])
	warned_x = made_x
	warned_y = made_y
	warned_tick = made_tick


## The player's credits, power and queues. A player past the World's per-player arrays (a hand-built
## World, or the neutral 0 whose entries nothing writes) keeps the empty queues and the zeros.
func _take_player(world: World) -> void:
	queue_slots = world.queue_slots
	if player < 1 or player >= world.credits.size():
		return
	credits = world.credits[player]
	power_made = _entry(world.power_made, player)
	power_used = _entry(world.power_used, player)
	own_strike_tick = _entry(world.strike_tick, player)
	low_power = Power.is_low(world, player)
	var first: int = player * TABS
	queue_count = world.queue_count.slice(first, first + TABS)
	queue_progress = world.queue_progress.slice(first, first + TABS)
	queue_type = world.queue_type.slice(first * queue_slots, (first + TABS) * queue_slots)
	rally_x = world.rally_x.slice(first, first + TABS)
	rally_y = world.rally_y.slice(first, first + TABS)
	var types: int = world.type_ids.size()
	_type_ammo = world.type_ammo.duplicate()
	if (player + 1) * types <= world.mod_ammo.size():
		_mod_ammo = world.mod_ammo.slice(player * types, (player + 1) * types)
	if (player + 1) * types <= world.mission_allowed.size():
		_allowed = world.mission_allowed.slice(player * types, (player + 1) * types)


## The mission's public state and the player's own group members (see the header); nothing without
## a mission. At most `MissionRulesDef.MEMBERS_MAX` members, kept ascending by id as they come.
func _take_mission(world: World) -> void:
	if world.mission_period == 0:
		return
	mission_flags = world.mission_flags.duplicate()
	mission_obj_state = world.mission_obj_state.duplicate()
	mission_areas = world.mission_areas.duplicate()
	var stride: int = MissionLoad.Group.STRIDE
	var groups: PackedInt32Array = world.mission_groups
	for group: int in world.mission_group_size.size():
		if groups[group * stride + MissionLoad.Group.OWNER] != player:
			continue
		var keep: bool = (
			groups[group * stride + MissionLoad.Group.FLAGS] & MissionGroupDef.Flag.AI_KEEP != 0
		)
		var bits: int = MISSION_MEMBER | (MISSION_KEEP if keep else 0)
		var first: int = groups[group * stride + MissionLoad.Group.FIRST]
		for slot: int in range(first, first + world.mission_group_size[group]):
			var id: int = world.mission_member_id[slot]
			if id == 0 or world.mission_member_state[slot] != MissionGroupDef.MemberState.LIVE:
				continue
			# MissionLoad writes each id into one group's stretch only (a spawn, a SPAWN action and a
			# site each fill one group), so an id is inserted once.
			var at: int = _member_id.bsearch(id)
			_member_id.insert(at, id)
			_member_bits.insert(at, bits)
	var site_stride: int = MissionLoad.Site.STRIDE
	for site: int in world.mission_site_freed.size():
		var holding: int = world.mission_sites[site * site_stride + MissionLoad.Site.HOLDING]
		var first_slot: int = groups[holding * stride + MissionLoad.Group.FIRST]
		var at: int = _member_id.bsearch(world.mission_member_id[first_slot])
		if at < _member_id.size() and _member_id[at] == world.mission_member_id[first_slot]:
			_member_bits[at] |= MISSION_HOLDING  # Only when the holding group is the player's own.


## The player's block of the last-seen records, as `ghost_*` copies. A player past the World's
## arrays (the neutral 0, a hand-built World) and a count that the arrays cannot hold keep none.
func _take_ghosts(world: World) -> void:
	var cap: int = world.ghost_cap
	if player < 1 or player >= world.ghost_count.size() or cap < 1:
		return
	var first: int = player * cap
	var count: int = clampi(world.ghost_count[player], 0, cap)
	if first + count > world.ghost_id.size():
		return
	ghost_count = count
	ghost_id = world.ghost_id.slice(first, first + count)
	ghost_type = world.ghost_type.slice(first, first + count)
	ghost_owner = world.ghost_owner.slice(first, first + count)
	ghost_cell = world.ghost_cell.slice(first, first + count)


## The player's own mines and its records of the others', as copies. A player past the World's
## arrays (the neutral 0, a hand-built World) keeps none.
func _take_mines(world: World) -> void:
	var cap: int = world.mine_known_cap
	var owners: PackedInt32Array = world.mine_owner
	var cells: PackedInt32Array = world.mine_cell
	var ids: PackedInt32Array = world.mine_id
	var armed: PackedInt32Array = world.mine_armed_tick
	var made_cell: PackedInt32Array = PackedInt32Array()
	var made_id: PackedInt32Array = PackedInt32Array()
	var made_armed: PackedInt32Array = PackedInt32Array()
	for index: int in mini(world.mine_count, mini(owners.size(), mini(cells.size(), ids.size()))):
		if owners[index] == player and index < armed.size():
			made_cell.append(cells[index])
			made_id.append(ids[index])
			made_armed.append(armed[index])
	own_mines = made_cell
	own_mine_id = made_id
	own_mine_armed = made_armed
	if player < 1 or player >= world.mine_seen_count.size() or cap < 1:
		return
	var first: int = player * cap
	var count: int = clampi(world.mine_seen_count[player], 0, cap)
	if first + count > world.mine_seen_id.size():
		return
	known_mines = world.mine_seen_cell.slice(first, first + count)
	known_mine_id = world.mine_seen_id.slice(first, first + count)
	known_mine_owner = world.mine_seen_owner.slice(first, first + count)


## The one pass over the rows: copies the columns (one `duplicate()` each), then sorts each row
## into `own_rows`, `seen_rows` or neither, in ascending order, and records which in `_shown`. A
## row of another owner is seen when the visible count of its cell is above 0 in the player's
## block, as `Targeting.sees` says (the rule, inlined over the copied columns); a player the fog
## has no block for sees every row, as there. The lists are built in locals, so that the loop
## reads no member, and stored last.
@warning_ignore("integer_division")
func _take_rows(world: World) -> void:
	_ids = world.unit_id.duplicate()
	_owner = world.owner.duplicate()
	_type = world.type_index.duplicate()
	_pos_x = world.pos_x.duplicate()
	_pos_y = world.pos_y.duplicate()
	_hp = world.hp.duplicate()
	_build_left = world.build_left.duplicate()
	_order = world.order.duplicate()
	_target = world.target.duplicate()
	_harvest_mode = world.harvest_mode.duplicate()
	_home = world.home.duplicate()
	_ammo = world.ammo.duplicate()
	_ready_tick = world.ready_tick.duplicate()
	_offline_until = world.offline_until.duplicate()
	_cargo = world.cargo.duplicate()
	_carry_mode = world.carry_mode.duplicate()
	_deploy_cell = world.deploy_cell.duplicate()
	var fog: FogGrid = world.fog
	var cols: int = fog.cols
	var lines: int = fog.rows
	var cells: int = fog.cells
	var visible: PackedInt32Array = fog.visible
	var sees_all: bool = (
		player < 1
		or player > fog.player_count
		or cols < 1
		or lines < 1
		or cells % cols != 0
		or cells / cols != lines
	)
	var block: int = (player - 1) * cells
	var width: int = cols * MILLI_PER_TILE
	var height: int = lines * MILLI_PER_TILE
	var owners: PackedInt32Array = _owner
	var xs: PackedInt32Array = _pos_x
	var ys: PackedInt32Array = _pos_y
	var count: int = _ids.size()
	var shown: PackedByteArray = PackedByteArray()
	shown.resize(count)
	var stances: PackedInt32Array = world.stance
	var own_stances: PackedInt32Array = PackedInt32Array()
	var own: PackedInt32Array = PackedInt32Array()
	var seen: PackedInt32Array = PackedInt32Array()
	for row: int in count:
		if owners[row] == player:
			own.append(row)
			own_stances.append(stances[row])
			shown[row] = _OWN
			continue
		var is_seen: bool = sees_all
		if not is_seen:
			var px: int = xs[row]
			var py: int = ys[row]
			if px * 2 > width and px % MILLI_PER_TILE == 0:
				px -= 1
			if py * 2 > height and py % MILLI_PER_TILE == 0:
				py -= 1
			# `clampi` written out: this loop runs once a row of the World, on every think.
			var cell_col: int = px / MILLI_PER_TILE
			if cell_col < 0:
				cell_col = 0
			elif cell_col >= cols:
				cell_col = cols - 1
			var cell_line: int = py / MILLI_PER_TILE
			if cell_line < 0:
				cell_line = 0
			elif cell_line >= lines:
				cell_line = lines - 1
			is_seen = visible[block + cell_line * cols + cell_col] > 0
		if is_seen:
			seen.append(row)
			shown[row] = _SEEN
	# Separate copies: a caller's write through columns() must not reach the getters' columns.
	_public = [
		_ids.duplicate(),
		_owner.duplicate(),
		_type.duplicate(),
		_pos_x.duplicate(),
		_pos_y.duplicate(),
		_hp.duplicate(),
		_build_left.duplicate(),
	]
	_shown = shown
	own_rows = own
	own_stance = own_stances
	seen_rows = seen


## What the player may read of `row`: `_OWN`, `_SEEN`, or `_HIDDEN` for a row outside the table.
func _level(row: int) -> int:
	return _shown[row] if row >= 0 and row < _shown.size() else _HIDDEN


## `table[index]`, or 0 past the table.
static func _entry(table: PackedInt32Array, index: int) -> int:
	return table[index] if index >= 0 and index < table.size() else 0
